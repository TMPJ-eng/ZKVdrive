import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:sodium_libs/sodium_libs_sumo.dart';

import '../crypto/crypto.dart';
import '../storage/storage.dart';
import 'vault_exceptions.dart';
import 'vault_index.dart';

/// Strategy used when `VaultManager` detects that `index.enc` was modified by
/// another device before a local write.
enum VaultConflictStrategy {
  /// Refuse the write and throw [VaultSyncConflictException] so the caller can
  /// explicitly refresh or prompt the user.
  failOnConflict,

  /// Pull and decrypt the latest remote `index.enc`, re-apply the local
  /// mutation on top of it, and re-upload with optimistic concurrency control.
  pullAndMerge,
}

/// High-level orchestrator for a ZKVdrive zero-knowledge vault.
///
/// Coordinates [VaultCryptoEngine] and any [CloudStorageProvider] while
/// enforcing multi-device optimistic concurrency control on `index.enc`
/// (verifying remote ETag / `modifiedAt` before every index mutation).
class VaultManager {
  VaultManager({
    required this._storage,
    required this._crypto,
    this.conflictStrategy = VaultConflictStrategy.pullAndMerge,
    Random? random,
  }) : _random = random ?? Random.secure();

  final CloudStorageProvider _storage;
  final VaultCryptoEngine _crypto;
  final VaultConflictStrategy conflictStrategy;
  final Random _random;

  VaultConfig? _config;
  SecureKey? _masterKey;
  VaultIndex? _index;
  RemoteFileMetadata? _lastSyncedIndexMeta;

  bool get isUnlocked => _masterKey != null && _config != null && _index != null;
  VaultConfig? get config => _config;
  VaultIndex get currentIndex => _requireIndex();
  RemoteFileMetadata? get lastSyncedIndexMetadata => _lastSyncedIndexMeta;

  /// Checks whether `vault.json` already exists in `ZKVdrive_Vault/` on the
  /// connected cloud storage provider.
  Future<bool> hasExistingVault() async {
    await _storage.ensureVaultFolder();
    final meta = await _storage.getFileMetadata(VaultRemotePaths.vaultConfig);
    return meta != null;
  }

  /// Downloads `vault.json` (public KDF metadata only) and returns its
  /// `vaultId`, or `null` if no vault exists yet.
  Future<String?> fetchRemoteVaultId() async {
    await _storage.ensureVaultFolder();
    final meta = await _storage.getFileMetadata(VaultRemotePaths.vaultConfig);
    if (meta == null) return null;
    final cfg = await _downloadVaultConfig();
    return cfg.vaultId;
  }

  /// Creates a new vault on the connected cloud storage (`vault.json` + empty
  /// encrypted `index.enc`) and returns the one-time human-readable recovery key.
  Future<String> createVault(
    String masterPassword, {
    Argon2Profile profile = Argon2Profile.moderate,
  }) async {
    await _storage.ensureVaultFolder();

    final created = _crypto.createVault(masterPassword, profile: profile);
    final initialIndex = VaultIndex.empty();

    try {
      // Upload vault.json
      final configBytes = Uint8List.fromList(
        utf8.encode(created.config.toJsonString(pretty: true)),
      );
      await _storage.uploadStream(
        remotePath: VaultRemotePaths.vaultConfig,
        dataStream: Stream.value(configBytes),
        contentLength: configBytes.length,
        contentType: 'application/json',
      );

      // Upload initial encrypted index.enc
      final encryptedIndex = _crypto.encryptMetadata(
        initialIndex.toJson(),
        masterKey: created.masterKey,
        associatedData: _indexAad(created.config.vaultId),
      );
      final indexMeta = await _storage.uploadStream(
        remotePath: VaultRemotePaths.vaultIndex,
        dataStream: Stream.value(encryptedIndex),
        contentLength: encryptedIndex.length,
      );

      _masterKey?.dispose();
      _config = created.config;
      _masterKey = created.masterKey;
      _index = initialIndex;
      _lastSyncedIndexMeta = indexMeta;

      return created.recoveryKey;
    } catch (_) {
      created.masterKey.dispose();
      rethrow;
    }
  }

  /// Downloads `vault.json`, unlocks the master key with [masterPassword], and
  /// downloads + decrypts `index.enc`.
  Future<VaultIndex> unlockWithPassword(String masterPassword) async {
    await _storage.ensureVaultFolder();
    final config = await _downloadVaultConfig();
    final masterKey = _crypto.unlockWithPassword(config, masterPassword);

    try {
      _masterKey?.dispose();
      _config = config;
      _masterKey = masterKey;
      return await syncIndex();
    } catch (_) {
      masterKey.dispose();
      _config = null;
      _masterKey = null;
      rethrow;
    }
  }

  /// Downloads `vault.json`, recovers the master key with [recoveryKey], and
  /// downloads + decrypts `index.enc`.
  Future<VaultIndex> unlockWithRecoveryKey(String recoveryKey) async {
    await _storage.ensureVaultFolder();
    final config = await _downloadVaultConfig();
    final masterKey = _crypto.unlockWithRecoveryKey(config, recoveryKey);

    try {
      _masterKey?.dispose();
      _config = config;
      _masterKey = masterKey;
      return await syncIndex();
    } catch (_) {
      masterKey.dispose();
      _config = null;
      _masterKey = null;
      rethrow;
    }
  }

  /// Unlocks the vault using a 32-byte [masterKey] retrieved from the device's
  /// hardware keychain/keystore (e.g. after biometric authentication).
  Future<VaultIndex> unlockWithMasterKey(SecureKey masterKey) async {
    await _storage.ensureVaultFolder();
    final config = await _downloadVaultConfig();
    try {
      _masterKey?.dispose();
      _config = config;
      _masterKey = masterKey;
      return await syncIndex();
    } catch (_) {
      masterKey.dispose();
      _config = null;
      _masterKey = null;
      rethrow;
    }
  }

  /// Temporarily exposes the unlocked master key bytes inside [callback] (e.g.
  /// to store it in the device's hardware keychain when enabling biometric
  /// unlock). Callers must not persist the raw bytes outside secure storage.
  T runWithMasterKeyUnlocked<T>(T Function(Uint8List rawMasterKey) callback) {
    final masterKey = _requireMasterKey();
    return masterKey.runUnlockedSync(callback);
  }

  /// Locks the vault and securely zeros the in-memory master key.
  void lock() {
    _masterKey?.dispose();
    _masterKey = null;
    _config = null;
    _index = null;
    _lastSyncedIndexMeta = null;
  }

  /// Fetches and decrypts the latest `index.enc` from remote storage and
  /// updates the tracked ETag / `modifiedAt` watermark.
  Future<VaultIndex> syncIndex() async {
    final masterKey = _requireMasterKey();
    final config = _requireConfig();

    final remoteMeta = await _storage.getFileMetadata(VaultRemotePaths.vaultIndex);
    if (remoteMeta == null) {
      throw const VaultNotInitializedException(
        'Remote vault index (index.enc) is missing.',
      );
    }

    final encryptedBytes = await _collectBytes(
      _storage.downloadStream(VaultRemotePaths.vaultIndex),
    );
    final decodedMap = _crypto.decryptMetadata(
      encryptedBytes,
      masterKey: masterKey,
      associatedData: _indexAad(config.vaultId),
    );

    final index = VaultIndex.fromJson(decodedMap);
    _index = index;
    _lastSyncedIndexMeta = remoteMeta;
    return index;
  }

  /// Creates a new folder in the encrypted index after verifying remote sync.
  Future<VaultFolderEntry> createFolder({
    required String name,
    String? parentId,
  }) async {
    _requireMasterKey();
    final now = DateTime.now().toUtc();
    final entry = VaultFolderEntry(
      id: _generateUuidV4(),
      name: name,
      parentId: parentId,
      createdAt: now,
      modifiedAt: now,
    );

    await _commitIndexMutation((current) {
      return current.copyWith(
        revision: current.revision + 1,
        updatedAt: DateTime.now().toUtc(),
        folders: [...current.folders, entry],
      );
    });

    return entry;
  }

  /// Encrypts [plaintextStream] in 64 KiB streaming chunks, uploads it to
  /// `blobs/<uuid>.enc`, and records the file entry in `index.enc` (checking
  /// remote ETag / `modifiedAt` first).
  Future<VaultFileEntry> uploadFile({
    required String name,
    required Stream<List<int>> plaintextStream,
    required int plaintextSize,
    String mimeType = 'application/octet-stream',
    String? folderId,
    void Function(int bytesProcessed, int totalBytes)? onProgress,
  }) async {
    final masterKey = _requireMasterKey();
    final fileId = _generateUuidV4();
    final now = DateTime.now().toUtc();
    final entry = VaultFileEntry(
      id: fileId,
      name: name,
      folderId: folderId,
      size: plaintextSize,
      mimeType: mimeType,
      createdAt: now,
      modifiedAt: now,
    );

    // 1. Stream-encrypt and upload the blob under its opaque UUID path first.
    final trackedPlaintext = onProgress == null
        ? plaintextStream
        : _trackStreamProgress(plaintextStream, plaintextSize, onProgress);

    final encryptedStream = _crypto.encryptStream(
      trackedPlaintext,
      masterKey: masterKey,
    );
    await _storage.uploadStream(
      remotePath: entry.blobPath,
      dataStream: encryptedStream,
    );

    // 2. Atomically update index.enc with remote ETag/modifiedAt verification.
    try {
      await _commitIndexMutation((current) {
        return current.copyWith(
          revision: current.revision + 1,
          updatedAt: DateTime.now().toUtc(),
          files: [...current.files, entry],
        );
      });
    } catch (_) {
      // Avoid leaving an orphan encrypted blob if index commit failed.
      try {
        await _storage.deleteFile(entry.blobPath);
      } catch (_) {}
      rethrow;
    }

    return entry;
  }

  /// Streams and decrypts the file identified by [fileId] on the fly.
  Stream<Uint8List> downloadFile(
    String fileId, {
    void Function(int bytesProcessed, int totalBytes)? onProgress,
  }) {
    final masterKey = _requireMasterKey();
    final index = _requireIndex();

    final idx = index.files.indexWhere((f) => f.id == fileId);
    if (idx == -1) {
      throw VaultEntryNotFoundException('File not found in index: $fileId');
    }
    final entry = index.files[idx];

    final encryptedStream = _storage.downloadStream(
      VaultRemotePaths.blobPath(fileId),
    );
    final decrypted = _crypto.decryptStream(
      encryptedStream,
      masterKey: masterKey,
    );
    if (onProgress == null) {
      return decrypted;
    }
    return _trackUint8StreamProgress(decrypted, entry.size, onProgress);
  }

  /// Moves a file to [targetFolderId] (`null` for vault root).
  Future<VaultFileEntry> moveFile({
    required String fileId,
    required String? targetFolderId,
  }) async {
    _requireMasterKey();
    late VaultFileEntry updatedEntry;

    await _commitIndexMutation((current) {
      final idx = current.files.indexWhere((f) => f.id == fileId);
      if (idx == -1) {
        throw VaultEntryNotFoundException('File not found in index: $fileId');
      }
      if (targetFolderId != null &&
          !current.folders.any((f) => f.id == targetFolderId)) {
        throw VaultEntryNotFoundException(
          'Target folder not found: $targetFolderId',
        );
      }
      final updatedFiles = [...current.files];
      updatedEntry = updatedFiles[idx].copyWith(
        folderId: targetFolderId,
        modifiedAt: DateTime.now().toUtc(),
      );
      updatedFiles[idx] = updatedEntry;

      return current.copyWith(
        revision: current.revision + 1,
        updatedAt: DateTime.now().toUtc(),
        files: updatedFiles,
      );
    });

    return updatedEntry;
  }

  /// Renames a folder inside `index.enc`.
  Future<VaultFolderEntry> renameFolder({
    required String folderId,
    required String newName,
  }) async {
    _requireMasterKey();
    late VaultFolderEntry updatedEntry;

    await _commitIndexMutation((current) {
      final idx = current.folders.indexWhere((f) => f.id == folderId);
      if (idx == -1) {
        throw VaultEntryNotFoundException('Folder not found: $folderId');
      }
      final updatedFolders = [...current.folders];
      updatedEntry = updatedFolders[idx].copyWith(
        name: newName,
        modifiedAt: DateTime.now().toUtc(),
      );
      updatedFolders[idx] = updatedEntry;

      return current.copyWith(
        revision: current.revision + 1,
        updatedAt: DateTime.now().toUtc(),
        folders: updatedFolders,
      );
    });

    return updatedEntry;
  }

  /// Recursively deletes a folder, its descendant folders, all files inside
  /// them, and their remote encrypted blobs.
  Future<void> deleteFolder(String folderId) async {
    _requireMasterKey();
    final blobPathsToDelete = <String>[];

    await _commitIndexMutation((current) {
      if (!current.folders.any((f) => f.id == folderId)) {
        throw VaultEntryNotFoundException('Folder not found: $folderId');
      }

      final removedFolderIds = <String>{folderId};
      var added = true;
      while (added) {
        added = false;
        for (final folder in current.folders) {
          if (folder.parentId != null &&
              removedFolderIds.contains(folder.parentId) &&
              removedFolderIds.add(folder.id)) {
            added = true;
          }
        }
      }

      blobPathsToDelete
        ..clear()
        ..addAll(
          current.files
              .where((f) =>
                  f.folderId != null && removedFolderIds.contains(f.folderId))
              .map((f) => f.blobPath),
        );

      return current.copyWith(
        revision: current.revision + 1,
        updatedAt: DateTime.now().toUtc(),
        folders: current.folders
            .where((f) => !removedFolderIds.contains(f.id))
            .toList(),
        files: current.files
            .where((f) =>
                f.folderId == null || !removedFolderIds.contains(f.folderId))
            .toList(),
      );
    });

    for (final blobPath in blobPathsToDelete) {
      try {
        await _storage.deleteFile(blobPath);
      } on StorageNotFoundException {
        // Already removed on another device.
      }
    }
  }

  /// Renames a file inside `index.enc` (no remote blob re-upload required).
  Future<VaultFileEntry> renameFile({
    required String fileId,
    required String newName,
  }) async {
    _requireMasterKey();
    late VaultFileEntry updatedEntry;

    await _commitIndexMutation((current) {
      final idx = current.files.indexWhere((f) => f.id == fileId);
      if (idx == -1) {
        throw VaultEntryNotFoundException('File not found in index: $fileId');
      }
      final updatedFiles = [...current.files];
      updatedEntry = updatedFiles[idx].copyWith(
        name: newName,
        modifiedAt: DateTime.now().toUtc(),
      );
      updatedFiles[idx] = updatedEntry;

      return current.copyWith(
        revision: current.revision + 1,
        updatedAt: DateTime.now().toUtc(),
        files: updatedFiles,
      );
    });

    return updatedEntry;
  }

  /// Removes a file from `index.enc` (with multi-device conflict check) and
  /// deletes its remote encrypted blob `blobs/<uuid>.enc`.
  Future<void> deleteFile(String fileId) async {
    _requireMasterKey();

    await _commitIndexMutation((current) {
      final exists = current.files.any((f) => f.id == fileId);
      if (!exists) {
        throw VaultEntryNotFoundException('File not found in index: $fileId');
      }
      return current.copyWith(
        revision: current.revision + 1,
        updatedAt: DateTime.now().toUtc(),
        files: current.files.where((f) => f.id != fileId).toList(),
      );
    });

    try {
      await _storage.deleteFile(VaultRemotePaths.blobPath(fileId));
    } on StorageNotFoundException {
      // Blob was already removed by another device.
    }
  }

  /// Verifies the remote ETag / `modifiedAt` of `index.enc` before applying
  /// [mutate] and uploading the new encrypted `index.enc`.
  Future<VaultIndex> _commitIndexMutation(
    VaultIndex Function(VaultIndex current) mutate,
  ) async {
    final masterKey = _requireMasterKey();
    final config = _requireConfig();

    for (var attempt = 0; attempt < 2; attempt++) {
      final remoteMeta = await _storage.getFileMetadata(
        VaultRemotePaths.vaultIndex,
      );

      if (_hasRemoteChanged(remoteMeta)) {
        if (conflictStrategy == VaultConflictStrategy.failOnConflict) {
          throw VaultSyncConflictException(
            'Remote index.enc changed on another device '
            '(local ETag: ${_lastSyncedIndexMeta?.etag}, '
            'remote ETag: ${remoteMeta?.etag}, '
            'local modifiedAt: ${_lastSyncedIndexMeta?.modifiedAt}, '
            'remote modifiedAt: ${remoteMeta?.modifiedAt}). '
            'Call syncIndex() before modifying the vault.',
          );
        }
        // Pull latest remote index so local mutation merges on top of it.
        await syncIndex();
      }

      final nextIndex = mutate(_requireIndex());
      final encryptedBytes = _crypto.encryptMetadata(
        nextIndex.toJson(),
        masterKey: masterKey,
        associatedData: _indexAad(config.vaultId),
      );

      try {
        final uploadedMeta = await _storage.uploadStream(
          remotePath: VaultRemotePaths.vaultIndex,
          dataStream: Stream.value(encryptedBytes),
          contentLength: encryptedBytes.length,
          expectedEtag: _lastSyncedIndexMeta?.etag,
        );
        _index = nextIndex;
        _lastSyncedIndexMeta = uploadedMeta;
        return nextIndex;
      } on StorageConflictException catch (e) {
        if (conflictStrategy == VaultConflictStrategy.failOnConflict ||
            attempt == 1) {
          throw VaultSyncConflictException(
            'Concurrent write conflict while uploading index.enc.',
            e,
          );
        }
        await syncIndex();
      }
    }

    throw const VaultSyncConflictException(
      'Failed to commit index.enc after conflict retry.',
    );
  }

  bool _hasRemoteChanged(RemoteFileMetadata? remote) {
    final last = _lastSyncedIndexMeta;
    if (last == null && remote == null) return false;
    if (last == null || remote == null) return true;

    if (last.etag != null && remote.etag != null) {
      return last.etag != remote.etag;
    }
    return !last.modifiedAt.isAtSameMomentAs(remote.modifiedAt);
  }

  Future<VaultConfig> _downloadVaultConfig() async {
    final meta = await _storage.getFileMetadata(VaultRemotePaths.vaultConfig);
    if (meta == null) {
      throw const VaultNotInitializedException(
        'Remote vault.json not found in ZKVdrive_Vault/.',
      );
    }

    final bytes = await _collectBytes(
      _storage.downloadStream(VaultRemotePaths.vaultConfig),
    );
    return VaultConfig.fromJsonString(utf8.decode(bytes));
  }

  SecureKey _requireMasterKey() {
    final key = _masterKey;
    if (key == null) throw const VaultLockedException();
    return key;
  }

  VaultConfig _requireConfig() {
    final cfg = _config;
    if (cfg == null) throw const VaultLockedException();
    return cfg;
  }

  VaultIndex _requireIndex() {
    final idx = _index;
    if (idx == null) throw const VaultLockedException();
    return idx;
  }

  String _indexAad(String vaultId) => 'index.enc:$vaultId';

  Future<Uint8List> _collectBytes(Stream<Uint8List> stream) async {
    final builder = BytesBuilder(copy: false);
    await for (final chunk in stream) {
      builder.add(chunk);
    }
    return builder.takeBytes();
  }

  Stream<List<int>> _trackStreamProgress(
    Stream<List<int>> source,
    int totalBytes,
    void Function(int bytesProcessed, int totalBytes) onProgress,
  ) async* {
    var processed = 0;
    onProgress(0, totalBytes);
    await for (final chunk in source) {
      processed += chunk.length;
      onProgress(processed, totalBytes);
      yield chunk;
    }
  }

  Stream<Uint8List> _trackUint8StreamProgress(
    Stream<Uint8List> source,
    int totalBytes,
    void Function(int bytesProcessed, int totalBytes) onProgress,
  ) async* {
    var processed = 0;
    onProgress(0, totalBytes);
    await for (final chunk in source) {
      processed += chunk.length;
      onProgress(processed, totalBytes);
      yield chunk;
    }
  }

  String _generateUuidV4() {
    final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0F) | 0x40; // version 4
    bytes[8] = (bytes[8] & 0x3F) | 0x80; // RFC 4122 variant

    String hex(int start, int end) => bytes
        .sublist(start, end)
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();

    return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
  }
}
