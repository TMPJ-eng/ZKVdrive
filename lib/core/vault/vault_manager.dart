import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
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

/// Persistent store for the highest seen `index.enc` revision per `vaultId`,
/// enabling rollback detection even across application restarts.
abstract interface class VaultRevisionStore {
  Future<int> readHighestRevision(String vaultId);
  Future<void> writeHighestRevision(String vaultId, int revision);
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
    this.revisionStore,
    Random? random,
  }) : _random = random ?? Random.secure();

  static const int maxVaultConfigBytes = 1 * 1024 * 1024; // 1 MiB
  static const int maxVaultIndexBytes = 64 * 1024 * 1024; // 64 MiB

  final CloudStorageProvider _storage;
  final VaultCryptoEngine _crypto;
  final VaultConflictStrategy conflictStrategy;
  final VaultRevisionStore? revisionStore;
  final Random _random;

  VaultConfig? _config;
  SecureKey? _masterKey;
  VaultIndex? _index;
  RemoteFileMetadata? _lastSyncedIndexMeta;
  int _highestSeenRevision = 0;

  /// Serializes `index.enc` read-modify-write commits so multiple parallel
  /// `uploadFile()` calls encrypt & upload their `blobs/<uuid>.enc` concurrently
  /// without racing on `index.enc`'s ETag.
  Future<void> _indexCommitQueue = Future<void>.value();

  Future<T> _runIndexCommitSerialized<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _indexCommitQueue = _indexCommitQueue.then((_) async {
      try {
        completer.complete(await action());
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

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
      maxBytes: maxVaultIndexBytes,
    );
    final decodedMap = _crypto.decryptMetadata(
      encryptedBytes,
      masterKey: masterKey,
      associatedData: _indexAad(config.vaultId),
    );

    final index = VaultIndex.fromJson(decodedMap);
    if (revisionStore != null) {
      final persisted = await revisionStore!.readHighestRevision(config.vaultId);
      if (persisted > _highestSeenRevision) {
        _highestSeenRevision = persisted;
      }
    }
    if (index.revision < _highestSeenRevision) {
      throw VaultSyncConflictException(
        'Remote index.enc rollback detected '
        '(remote revision ${index.revision} < local watermark $_highestSeenRevision).',
      );
    }
    _highestSeenRevision = index.revision;
    if (revisionStore != null) {
      await revisionStore!.writeHighestRevision(config.vaultId, index.revision);
    }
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

  /// Ensures all nested [relativeFolderPaths] (each a list of folder names
  /// relative to [baseParentId]) exist inside `index.enc` in **ONE SINGLE
  /// atomic `index.enc` commit** — avoiding hundreds of sequential HTTP writes
  /// when uploading large nested directories.
  ///
  /// Existing folders with matching `(parentId, name)` are reused without
  /// creating duplicates. Returns a map of `'seg1/seg2/...' -> folderId`.
  Future<Map<String, String>> ensureFolderTree({
    required String? baseParentId,
    required List<List<String>> relativeFolderPaths,
  }) async {
    _requireMasterKey();
    final resolvedIds = <String, String>{};
    if (relativeFolderPaths.isEmpty) return resolvedIds;

    await _commitIndexMutation((current) {
      final now = DateTime.now().toUtc();
      final folders = [...current.folders];
      var addedAny = false;

      for (final segments in relativeFolderPaths) {
        String? cursorParent = baseParentId;
        final pathParts = <String>[];
        for (final rawName in segments) {
          final name = rawName.trim();
          if (name.isEmpty) continue;
          pathParts.add(name);
          final key = pathParts.join('/');
          final cached = resolvedIds[key];
          if (cached != null) {
            cursorParent = cached;
            continue;
          }
          final existingIdx = folders.indexWhere(
            (f) => f.parentId == cursorParent && f.name == name,
          );
          if (existingIdx != -1) {
            final id = folders[existingIdx].id;
            resolvedIds[key] = id;
            cursorParent = id;
          } else {
            final newFolder = VaultFolderEntry(
              id: _generateUuidV4(),
              name: name,
              parentId: cursorParent,
              createdAt: now,
              modifiedAt: now,
            );
            folders.add(newFolder);
            resolvedIds[key] = newFolder.id;
            cursorParent = newFolder.id;
            addedAny = true;
          }
        }
      }

      if (!addedAny) {
        return current;
      }

      return current.copyWith(
        revision: current.revision + 1,
        updatedAt: DateTime.now().toUtc(),
        folders: folders,
      );
    });

    return resolvedIds;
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

    // 1. Stream-encrypt and upload the blob under its opaque UUID path first,
    //    computing the ciphertext SHA-256 on the fly so index.enc binds this
    //    fileId to its exact encrypted blob (prevents blob-swapping attacks).
    final trackedPlaintext = onProgress == null
        ? plaintextStream
        : _trackStreamProgress(plaintextStream, plaintextSize, onProgress);

    final encryptedStream = _crypto.encryptStream(
      trackedPlaintext,
      masterKey: masterKey,
    );
    final digestSink = _SingleDigestSink();
    final hashInput = sha256.startChunkedConversion(digestSink);
    final hashedEncryptedStream = _tapStream(
      encryptedStream,
      onData: hashInput.add,
      onDone: hashInput.close,
    );

    await _storage.uploadStream(
      remotePath: entry.blobPath,
      dataStream: hashedEncryptedStream,
    );
    final committedEntry = entry.copyWith(
      ciphertextSha256: digestSink.digest.toString().toLowerCase(),
    );

    // 2. Atomically update index.enc with remote ETag/modifiedAt verification.
    try {
      await _commitIndexMutation((current) {
        return current.copyWith(
          revision: current.revision + 1,
          updatedAt: DateTime.now().toUtc(),
          files: [...current.files, committedEntry],
        );
      });
    } catch (_) {
      // Avoid leaving an orphan encrypted blob if index commit failed.
      try {
        await _storage.deleteFile(entry.blobPath);
      } catch (_) {}
      rethrow;
    }

    return committedEntry;
  }

  /// Streams and decrypts the file identified by [fileId] on the fly,
  /// verifying the encrypted blob's SHA-256 against the authenticated hash
  /// stored in `index.enc` when present (detects blob-swapping attacks).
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

    final rawEncrypted = _storage.downloadStream(
      VaultRemotePaths.blobPath(fileId),
    );
    final expectedSha256 = entry.ciphertextSha256;
    final verifiedEncrypted = expectedSha256 == null
        ? rawEncrypted
        : _verifyCiphertextSha256Stream(
            rawEncrypted,
            expectedSha256: expectedSha256,
            fileId: fileId,
          );
    final decrypted = _crypto.decryptStream(
      verifiedEncrypted,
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

  /// Moves a folder to [targetParentId] (`null` for vault root), rejecting
  /// self-moves or moves into any of its own descendants (prevents cycles).
  Future<VaultFolderEntry> moveFolder({
    required String folderId,
    required String? targetParentId,
  }) async {
    _requireMasterKey();
    late VaultFolderEntry updatedEntry;

    await _commitIndexMutation((current) {
      final idx = current.folders.indexWhere((f) => f.id == folderId);
      if (idx == -1) {
        throw VaultEntryNotFoundException(
          'Folder not found in index: $folderId',
        );
      }
      if (targetParentId == folderId) {
        throw ArgumentError('Cannot move a folder into itself.');
      }
      if (targetParentId != null) {
        final targetExists =
            current.folders.any((f) => f.id == targetParentId);
        if (!targetExists) {
          throw VaultEntryNotFoundException(
            'Target parent folder not found: $targetParentId',
          );
        }
        // Walk up ancestors of targetParentId to guarantee no cycle is created.
        String? cursor = targetParentId;
        final visited = <String>{};
        while (cursor != null && visited.add(cursor)) {
          if (cursor == folderId) {
            throw ArgumentError(
              'Cannot move a folder into one of its own subfolders.',
            );
          }
          final parentIdx = current.folders.indexWhere((f) => f.id == cursor);
          if (parentIdx == -1) break;
          cursor = current.folders[parentIdx].parentId;
        }
      }

      if (current.folders[idx].parentId == targetParentId) {
        updatedEntry = current.folders[idx];
        return current;
      }

      final updatedFolders = [...current.folders];
      updatedEntry = updatedFolders[idx].copyWith(
        parentId: targetParentId,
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
  ) {
    return _runIndexCommitSerialized(() => _commitIndexMutationUnlocked(mutate));
  }

  Future<VaultIndex> _commitIndexMutationUnlocked(
    VaultIndex Function(VaultIndex current) mutate,
  ) async {
    final masterKey = _requireMasterKey();
    final config = _requireConfig();

    const maxAttempts = 4;
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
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

      final currentIndex = _requireIndex();
      final nextIndex = mutate(currentIndex);
      if (identical(nextIndex, currentIndex)) {
        return currentIndex;
      }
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
        if (nextIndex.revision > _highestSeenRevision) {
          _highestSeenRevision = nextIndex.revision;
          if (revisionStore != null) {
            await revisionStore!.writeHighestRevision(
              config.vaultId,
              nextIndex.revision,
            );
          }
        }
        _lastSyncedIndexMeta = uploadedMeta;
        return nextIndex;
      } on StorageConflictException catch (e) {
        if (conflictStrategy == VaultConflictStrategy.failOnConflict ||
            attempt == maxAttempts - 1) {
          throw VaultSyncConflictException(
            'Concurrent write conflict while uploading index.enc.',
            e,
          );
        }
        await Future<void>.delayed(
          Duration(milliseconds: 300 * (1 << attempt)),
        );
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
      maxBytes: maxVaultConfigBytes,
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

  Future<Uint8List> _collectBytes(
    Stream<Uint8List> stream, {
    required int maxBytes,
  }) async {
    final builder = BytesBuilder(copy: false);
    var total = 0;
    await for (final chunk in stream) {
      total += chunk.length;
      if (total > maxBytes) {
        throw FormatException(
          'Remote metadata exceeds maximum allowed size ($maxBytes bytes).',
        );
      }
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

  Stream<Uint8List> _tapStream(
    Stream<Uint8List> source, {
    required void Function(List<int> chunk) onData,
    required void Function() onDone,
  }) async* {
    await for (final chunk in source) {
      onData(chunk);
      yield chunk;
    }
    onDone();
  }

  Stream<List<int>> _verifyCiphertextSha256Stream(
    Stream<List<int>> source, {
    required String expectedSha256,
    required String fileId,
  }) async* {
    final sink = _SingleDigestSink();
    final hashInput = sha256.startChunkedConversion(sink);
    await for (final chunk in source) {
      hashInput.add(chunk);
      yield chunk;
    }
    hashInput.close();
    final actual = sink.digest.toString().toLowerCase();
    if (actual != expectedSha256.toLowerCase()) {
      throw CorruptedDataException(
        'Encrypted blob integrity mismatch for $fileId (possible blob swap).',
      );
    }
  }
}

class _SingleDigestSink implements Sink<Digest> {
  Digest? _digest;

  Digest get digest {
    final d = _digest;
    if (d == null) {
      throw StateError('Digest has not been finalized yet.');
    }
    return d;
  }

  @override
  void add(Digest data) {
    _digest = data;
  }

  @override
  void close() {}
}
