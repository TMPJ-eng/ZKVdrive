import 'dart:io';
import 'dart:typed_data';

import '../cloud_storage_provider.dart';
import '../remote_file_metadata.dart';
import '../storage_exceptions.dart';

/// Zero-configuration local folder implementation of [CloudStorageProvider].
///
/// Stores the exact same zero-knowledge layout (`ZKVdrive_Vault/vault.json`,
/// `index.enc`, `blobs/<uuid>.enc`) inside any user-chosen folder (local disk,
/// external SSD, USB drive, iCloud Drive folder, or Syncthing folder).
class LocalFolderStorageProvider implements CloudStorageProvider {
  LocalFolderStorageProvider({required this.rootDirectoryPath});

  final String rootDirectoryPath;

  static int _tempFileSeq = 0;

  bool _connected = false;
  Directory? _vaultDir;
  Directory? _blobsDir;

  @override
  String get providerId => 'local_folder';

  @override
  bool get isConnected => _connected;

  @override
  Future<void> connect() async {
    final root = Directory(rootDirectoryPath);
    if (!await root.exists()) {
      await root.create(recursive: true);
    }
    _connected = true;
  }

  @override
  Future<void> disconnect() async {
    _connected = false;
    _vaultDir = null;
    _blobsDir = null;
  }

  @override
  Future<RemoteFileMetadata> ensureVaultFolder() async {
    _requireConnected();
    final vault = Directory(
      '$rootDirectoryPath${Platform.pathSeparator}${VaultRemotePaths.vaultFolderName}',
    );
    if (!await vault.exists()) {
      await vault.create(recursive: true);
    }
    final blobs = Directory(
      '${vault.path}${Platform.pathSeparator}${VaultRemotePaths.blobsFolderName}',
    );
    if (!await blobs.exists()) {
      await blobs.create(recursive: true);
    }
    _vaultDir = vault;
    _blobsDir = blobs;

    final stat = await vault.stat();
    return RemoteFileMetadata(
      id: vault.path,
      path: '',
      name: VaultRemotePaths.vaultFolderName,
      size: 0,
      modifiedAt: stat.modified.toUtc(),
      isFolder: true,
    );
  }

  @override
  Future<List<RemoteFileMetadata>> listFiles({String? directoryPath}) async {
    await _ensureInitialized();
    final normalized = _normalize(directoryPath ?? '');
    final dir = normalized == VaultRemotePaths.blobsFolderName
        ? _blobsDir!
        : _vaultDir!;

    final results = <RemoteFileMetadata>[];
    await for (final entity in dir.list()) {
      if (entity is File) {
        final name = entity.uri.pathSegments.last;
        final relPath = normalized.isEmpty ? name : '$normalized/$name';
        results.add(await _metadataForFile(entity, relPath, name));
      }
    }
    return results;
  }

  @override
  Future<RemoteFileMetadata?> getFileMetadata(String remotePath) async {
    await _ensureInitialized();
    final normalized = _normalize(remotePath);
    final file = _resolveFile(normalized);
    if (!await file.exists()) return null;
    final name = normalized.split('/').last;
    return _metadataForFile(file, normalized, name);
  }

  @override
  Future<RemoteFileMetadata> uploadStream({
    required String remotePath,
    required Stream<List<int>> dataStream,
    int? contentLength,
    String contentType = 'application/octet-stream',
    String? expectedEtag,
  }) async {
    await _ensureInitialized();
    final normalized = _normalize(remotePath);
    final file = _resolveFile(normalized);

    if (expectedEtag != null) {
      final existingMeta = await getFileMetadata(normalized);
      if (existingMeta == null || existingMeta.etag != expectedEtag) {
        throw StorageConflictException(
          'Local file "$normalized" ETag mismatch '
          '(expected: $expectedEtag, actual: ${existingMeta?.etag}).',
        );
      }
    }

    final tempFile = File(
      '${file.path}.${DateTime.now().microsecondsSinceEpoch}.${_tempFileSeq++}.tmp',
    );
    final sink = tempFile.openWrite();
    try {
      await sink.addStream(dataStream);
      await sink.flush();
      await sink.close();
      await tempFile.rename(file.path);
    } catch (_) {
      try {
        await sink.close();
      } catch (_) {}
      try {
        if (await tempFile.exists()) await tempFile.delete();
      } catch (_) {}
      rethrow;
    }

    final name = normalized.split('/').last;
    return _metadataForFile(file, normalized, name);
  }

  @override
  Stream<Uint8List> downloadStream(String remotePath) async* {
    await _ensureInitialized();
    final normalized = _normalize(remotePath);
    final file = _resolveFile(normalized);
    if (!await file.exists()) {
      throw StorageNotFoundException('Local vault file not found: $normalized');
    }
    await for (final chunk in file.openRead()) {
      yield chunk is Uint8List ? chunk : Uint8List.fromList(chunk);
    }
  }

  @override
  Future<void> deleteFile(String remotePath) async {
    await _ensureInitialized();
    final normalized = _normalize(remotePath);
    final file = _resolveFile(normalized);
    if (!await file.exists()) {
      throw StorageNotFoundException('Local vault file not found: $normalized');
    }
    await file.delete();
  }

  Future<void> _ensureInitialized() async {
    _requireConnected();
    if (_vaultDir == null || _blobsDir == null) {
      await ensureVaultFolder();
    }
  }

  File _resolveFile(String normalizedPath) {
    final segments = normalizedPath.split('/');
    for (final seg in segments) {
      if (seg.isEmpty ||
          seg == '.' ||
          seg == '..' ||
          seg.contains(r'\') ||
          seg.contains('\x00')) {
        throw StorageNotFoundException(
          'Invalid or unsafe vault path: $normalizedPath',
        );
      }
    }
    if (segments.length == 1) {
      return File('${_vaultDir!.path}${Platform.pathSeparator}${segments.single}');
    }
    if (segments.length == 2 &&
        segments.first == VaultRemotePaths.blobsFolderName) {
      return File('${_blobsDir!.path}${Platform.pathSeparator}${segments[1]}');
    }
    throw StorageNotFoundException('Unsupported vault path: $normalizedPath');
  }

  Future<RemoteFileMetadata> _metadataForFile(
    File file,
    String relPath,
    String name,
  ) async {
    final stat = await file.stat();
    final modifiedUtc = stat.modified.toUtc();
    final etag = 'local-${modifiedUtc.microsecondsSinceEpoch}-${stat.size}';
    return RemoteFileMetadata(
      id: file.path,
      path: relPath,
      name: name,
      size: stat.size,
      modifiedAt: modifiedUtc,
      etag: etag,
    );
  }

  void _requireConnected() {
    if (!_connected) {
      throw const StorageAuthException(
        'LocalFolderStorageProvider is not connected.',
      );
    }
  }

  String _normalize(String path) =>
      path.trim().replaceAll(RegExp(r'^/+|/+$'), '');
}
