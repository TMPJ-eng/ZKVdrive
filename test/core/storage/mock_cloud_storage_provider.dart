import 'dart:typed_data';

import 'package:zkvdrive/core/storage/storage.dart';

class _StoredObject {
  _StoredObject({
    required this.id,
    required this.path,
    required this.name,
    required this.bytes,
    required this.modifiedAt,
    required this.version,
    required this.mimeType,
  });

  final String id;
  final String path;
  final String name;
  Uint8List bytes;
  DateTime modifiedAt;
  int version;
  String mimeType;
}

/// In-memory [CloudStorageProvider] simulating a shared remote cloud drive
/// (e.g. Google Drive) accessed concurrently by multiple devices.
class MockCloudStorageProvider implements CloudStorageProvider {
  MockCloudStorageProvider({this.emitEtags = true});

  /// Set to `false` to simulate providers that only expose `modifiedAt`.
  final bool emitEtags;

  bool _connected = false;
  bool _vaultFolderReady = false;
  int _nextId = 1;
  int _clockTick = 0;

  final Map<String, _StoredObject> _files = {};

  /// Exposes raw stored bytes for zero-knowledge assertions in tests.
  Map<String, Uint8List> get rawFiles => {
        for (final entry in _files.entries) entry.key: entry.value.bytes,
      };

  @override
  String get providerId => 'mock_cloud';

  @override
  bool get isConnected => _connected;

  @override
  Future<void> connect() async {
    _connected = true;
  }

  @override
  Future<void> disconnect() async {
    _connected = false;
  }

  @override
  Future<RemoteFileMetadata> ensureVaultFolder() async {
    _requireConnected();
    _vaultFolderReady = true;
    return RemoteFileMetadata(
      id: 'folder_vault_root',
      path: '',
      name: VaultRemotePaths.vaultFolderName,
      size: 0,
      modifiedAt: _nextTimestamp(),
      isFolder: true,
    );
  }

  @override
  Future<List<RemoteFileMetadata>> listFiles({String? directoryPath}) async {
    _requireVaultReady();
    final prefix = (directoryPath == null || directoryPath.isEmpty)
        ? ''
        : '${_normalize(directoryPath)}/';

    return _files.values.where((obj) {
      if (prefix.isEmpty) {
        return !obj.path.contains('/');
      }
      if (!obj.path.startsWith(prefix)) return false;
      final rest = obj.path.substring(prefix.length);
      return !rest.contains('/');
    }).map(_toMetadata).toList();
  }

  @override
  Future<RemoteFileMetadata?> getFileMetadata(String remotePath) async {
    _requireVaultReady();
    final obj = _files[_normalize(remotePath)];
    return obj == null ? null : _toMetadata(obj);
  }

  @override
  Future<RemoteFileMetadata> uploadStream({
    required String remotePath,
    required Stream<List<int>> dataStream,
    int? contentLength,
    String contentType = 'application/octet-stream',
    String? expectedEtag,
  }) async {
    _requireVaultReady();
    final path = _normalize(remotePath);
    final existing = _files[path];

    if (expectedEtag != null) {
      final currentEtag = existing == null ? null : _etagFor(existing);
      if (existing == null || currentEtag != expectedEtag) {
        throw StorageConflictException(
          'ETag mismatch for "$path": expected $expectedEtag, actual $currentEtag.',
        );
      }
    }

    final builder = BytesBuilder(copy: false);
    await for (final chunk in dataStream) {
      builder.add(chunk);
    }
    final bytes = builder.takeBytes();
    final now = _nextTimestamp();

    if (existing != null) {
      existing.bytes = bytes;
      existing.modifiedAt = now;
      existing.version += 1;
      existing.mimeType = contentType;
      return _toMetadata(existing);
    }

    final name = path.contains('/') ? path.split('/').last : path;
    final created = _StoredObject(
      id: 'mock_file_${_nextId++}',
      path: path,
      name: name,
      bytes: bytes,
      modifiedAt: now,
      version: 1,
      mimeType: contentType,
    );
    _files[path] = created;
    return _toMetadata(created);
  }

  @override
  Stream<Uint8List> downloadStream(String remotePath) async* {
    _requireVaultReady();
    final path = _normalize(remotePath);
    final obj = _files[path];
    if (obj == null) {
      throw StorageNotFoundException('Mock file not found: $path');
    }
    // Yield in 16 KiB slices to exercise streaming behavior.
    const sliceSize = 16 * 1024;
    for (var offset = 0; offset < obj.bytes.length; offset += sliceSize) {
      final end = (offset + sliceSize) < obj.bytes.length
          ? (offset + sliceSize)
          : obj.bytes.length;
      yield Uint8List.sublistView(obj.bytes, offset, end);
    }
  }

  @override
  Future<void> deleteFile(String remotePath) async {
    _requireVaultReady();
    final path = _normalize(remotePath);
    final removed = _files.remove(path);
    if (removed == null) {
      throw StorageNotFoundException('Mock file not found: $path');
    }
  }

  String? _etagFor(_StoredObject obj) =>
      emitEtags ? 'etag-v${obj.version}-${obj.bytes.length}' : null;

  RemoteFileMetadata _toMetadata(_StoredObject obj) => RemoteFileMetadata(
        id: obj.id,
        path: obj.path,
        name: obj.name,
        size: obj.bytes.length,
        modifiedAt: obj.modifiedAt,
        etag: _etagFor(obj),
        mimeType: obj.mimeType,
      );

  DateTime _nextTimestamp() =>
      DateTime.utc(2026, 12, 14, 16, 0, ++_clockTick);

  void _requireConnected() {
    if (!_connected) {
      throw const StorageAuthException('MockCloudStorageProvider is not connected.');
    }
  }

  void _requireVaultReady() {
    _requireConnected();
    if (!_vaultFolderReady) {
      throw const StorageNotFoundException(
        'Vault folder not initialized. Call ensureVaultFolder() first.',
      );
    }
  }

  String _normalize(String path) =>
      path.trim().replaceAll(RegExp(r'^/+|/+$'), '');
}
