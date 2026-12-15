import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../cloud_storage_provider.dart';
import '../remote_file_metadata.dart';
import '../storage_exceptions.dart';
import 'google_oauth_pkce.dart';

/// Google Drive REST API v3 implementation of [CloudStorageProvider].
///
/// Uses exclusively client-side OAuth 2.0 + PKCE (`drive.file` scope) and
/// organizes all encrypted data inside a dedicated `ZKVdrive_Vault/` folder:
/// - `ZKVdrive_Vault/vault.json`
/// - `ZKVdrive_Vault/index.enc`
/// - `ZKVdrive_Vault/blobs/<uuid>.enc`
class GoogleDriveProvider implements CloudStorageProvider {
  GoogleDriveProvider({
    required this._oauthClient,
    http.Client? httpClient,
    int? resumableChunkSize,
  })  : _httpClient = httpClient ?? http.Client(),
        _resumableChunkSizeOverride = resumableChunkSize;

  static const String _driveApiBase = 'https://www.googleapis.com/drive/v3';
  static const String _driveUploadBase =
      'https://www.googleapis.com/upload/drive/v3';
  static const String _folderMimeType = 'application/vnd.google-apps.folder';
  static const String _fileFields =
      'id,name,mimeType,size,modifiedTime,md5Checksum,version,parents';

  /// Google Drive resumable upload requires chunk sizes to be multiples of 256 KiB.
  static const int chunkQuantumBytes = 256 * 1024;

  /// Default resumable upload chunk size (16 MiB) — 64x larger than the 256 KiB
  /// minimum for dramatically higher throughput while keeping RAM usage modest.
  static const int defaultResumableChunkSize = 16 * 1024 * 1024;

  /// Global user-configurable upload chunk size in bytes (normalized to a
  /// multiple of 256 KiB). Takes effect immediately for all new uploads.
  static int globalResumableChunkSize = defaultResumableChunkSize;

  /// Normalizes any requested buffer size to a valid Google Drive chunk size
  /// (multiple of 256 KiB, minimum 256 KiB, maximum 2 GiB).
  static int normalizeChunkSize(int requestedBytes) {
    const minBytes = chunkQuantumBytes;
    const maxBytes = 2 * 1024 * 1024 * 1024; // 2 GiB
    final clamped = requestedBytes.clamp(minBytes, maxBytes);
    return (clamped ~/ chunkQuantumBytes) * chunkQuantumBytes;
  }

  final GoogleOAuthPkceClient _oauthClient;
  final http.Client _httpClient;
  final int? _resumableChunkSizeOverride;

  int get _effectiveChunkSize =>
      normalizeChunkSize(_resumableChunkSizeOverride ?? globalResumableChunkSize);

  String? _vaultFolderId;
  String? _blobsFolderId;

  /// Maps normalized remote paths (e.g. `index.enc`, `vault.json`) to their
  /// Google Drive file IDs so `getFileMetadata` can use strongly-consistent
  /// `files.get(id)` instead of eventually-consistent `files.list` search.
  final Map<String, String> _knownFileIds = <String, String>{};

  @override
  String get providerId => 'google_drive';

  @override
  bool get isConnected => _oauthClient.isAuthenticated;

  @override
  Future<void> connect() async {
    await _oauthClient.signIn();
  }

  @override
  Future<void> disconnect() async {
    _vaultFolderId = null;
    _blobsFolderId = null;
    _knownFileIds.clear();
    await _oauthClient.signOut();
  }

  @override
  Future<RemoteFileMetadata> ensureVaultFolder() async {
    final vaultFolder = await _findOrCreateFolder(
      name: VaultRemotePaths.vaultFolderName,
      parentId: null,
      relativePath: '',
    );
    _vaultFolderId = vaultFolder.id;

    final blobsFolder = await _findOrCreateFolder(
      name: VaultRemotePaths.blobsFolderName,
      parentId: vaultFolder.id,
      relativePath: VaultRemotePaths.blobsFolderName,
    );
    _blobsFolderId = blobsFolder.id;

    return vaultFolder;
  }

  @override
  Future<List<RemoteFileMetadata>> listFiles({String? directoryPath}) async {
    final parentId = await _resolveDirectoryId(directoryPath);
    final query = "'$parentId' in parents and trashed = false";
    final files = await _queryFiles(query, parentRelativePath: directoryPath ?? '');
    return files;
  }

  @override
  Future<RemoteFileMetadata?> getFileMetadata(String remotePath) async {
    final normalized = _normalizePath(remotePath);
    final cachedId = _knownFileIds[normalized];
    if (cachedId != null) {
      final token = await _oauthClient.getValidAccessToken();
      final uri = Uri.parse(
        '$_driveApiBase/files/$cachedId?fields=$_fileFields,trashed',
      );
      final response = await _sendWithRetry(
        () => _httpClient.get(
          uri,
          headers: {'Authorization': 'Bearer $token'},
        ),
      );
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        if (decoded['trashed'] == true) {
          _knownFileIds.remove(normalized);
          return null;
        }
        return _parseFileMetadata(decoded, explicitPath: normalized);
      }
      // File removed or endpoint not mocked in tests: clear cache & fall back.
      _knownFileIds.remove(normalized);
    }

    final (parentId, name) = await _resolveParentAndName(remotePath);
    final escapedName = _escapeDriveQueryValue(name);
    final query =
        "name = '$escapedName' and '$parentId' in parents and trashed = false";
    final matches = await _queryFiles(
      query,
      parentRelativePath: _dirname(remotePath),
    );
    if (matches.isEmpty) {
      return null;
    }
    final found = matches.first;
    _knownFileIds[normalized] = found.id;
    return found;
  }

  @override
  Future<RemoteFileMetadata> uploadStream({
    required String remotePath,
    required Stream<List<int>> dataStream,
    int? contentLength,
    String contentType = 'application/octet-stream',
    String? expectedEtag,
  }) async {
    final (parentId, name) = await _resolveParentAndName(remotePath);
    // New encrypted file blobs use fresh random UUID v4 paths (`blobs/<uuid>.enc`):
    // skip the redundant existence lookup when expectedEtag is null to save a
    // full HTTP round-trip on every uploaded file.
    final isNewBlob = expectedEtag == null &&
        _normalizePath(remotePath).startsWith('blobs/');
    final existing = isNewBlob ? null : await getFileMetadata(remotePath);

    if (expectedEtag != null) {
      if (existing == null || existing.etag != expectedEtag) {
        throw StorageConflictException(
          'Remote file "$remotePath" ETag mismatch '
          '(expected: $expectedEtag, actual: ${existing?.etag}).',
        );
      }
    }

    final sessionUri = await _initiateResumableUpload(
      existingFileId: existing?.id,
      parentId: parentId,
      name: name,
      contentType: contentType,
    );

    final uploaded = await _uploadChunksToSession(
      sessionUri: sessionUri,
      remotePath: remotePath,
      dataStream: dataStream,
      contentType: contentType,
    );
    _knownFileIds[_normalizePath(remotePath)] = uploaded.id;
    return uploaded;
  }

  @override
  Stream<Uint8List> downloadStream(String remotePath) async* {
    final metadata = await getFileMetadata(remotePath);
    if (metadata == null) {
      throw StorageNotFoundException('Remote file not found: $remotePath');
    }

    final token = await _oauthClient.getValidAccessToken();
    final uri = Uri.parse('$_driveApiBase/files/${metadata.id}?alt=media');
    final request = http.Request('GET', uri)
      ..headers['Authorization'] = 'Bearer $token';

    final response = await _httpClient.send(request);
    if (response.statusCode != 200) {
      final body = await response.stream.bytesToString();
      _throwForStatus(response.statusCode, 'downloadStream($remotePath)', body);
    }

    await for (final chunk in response.stream) {
      yield chunk is Uint8List ? chunk : Uint8List.fromList(chunk);
    }
  }

  @override
  Future<void> deleteFile(String remotePath) async {
    final metadata = await getFileMetadata(remotePath);
    if (metadata == null) {
      throw StorageNotFoundException('Remote file not found: $remotePath');
    }

    final token = await _oauthClient.getValidAccessToken();
    final uri = Uri.parse('$_driveApiBase/files/${metadata.id}');
    final response = await _httpClient.delete(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    );

    if (response.statusCode != 204 && response.statusCode != 200) {
      _throwForStatus(
        response.statusCode,
        'deleteFile($remotePath)',
        response.body,
      );
    }
    _knownFileIds.remove(_normalizePath(remotePath));
  }

  /// Executes a Google Drive HTTP request with automatic exponential backoff
  /// (1s -> 2s -> 4s -> 8s + jitter) on transient rate limits (HTTP 429,
  /// 403 userRateLimitExceeded/rateLimitExceeded), 5xx server errors, or
  /// transient network hiccups — essential for high-parallelism folder uploads.
  Future<http.Response> _sendWithRetry(
    Future<http.Response> Function() send, {
    int maxAttempts = 5,
  }) async {
    final rng = Random();
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      try {
        final response = await send();
        final isRetryableStatus = response.statusCode == 429 ||
            (response.statusCode >= 500 && response.statusCode < 600) ||
            (response.statusCode == 403 &&
                (response.body.contains('RateLimitExceeded') ||
                    response.body.contains('rateLimitExceeded')));
        if (!isRetryableStatus || attempt == maxAttempts - 1) {
          return response;
        }
      } catch (e) {
        if (attempt == maxAttempts - 1) rethrow;
      }
      final baseMs = 1000 * (1 << attempt); // 1s, 2s, 4s, 8s
      final jitterMs = rng.nextInt(450);
      await Future<void>.delayed(Duration(milliseconds: baseMs + jitterMs));
    }
    // Unreachable, kept for static analysis completeness.
    return send();
  }

  Future<RemoteFileMetadata> _findOrCreateFolder({
    required String name,
    required String? parentId,
    required String relativePath,
  }) async {
    final escaped = _escapeDriveQueryValue(name);
    final parentClause = parentId == null ? "'root' in parents" : "'$parentId' in parents";
    final query =
        "name = '$escaped' and mimeType = '$_folderMimeType' and $parentClause and trashed = false";

    final existing = await _queryFiles(query, parentRelativePath: '');
    if (existing.isNotEmpty) {
      return existing.first;
    }

    final token = await _oauthClient.getValidAccessToken();
    final uri = Uri.parse('$_driveApiBase/files?fields=$_fileFields');
    final body = <String, dynamic>{
      'name': name,
      'mimeType': _folderMimeType,
      if (parentId != null) 'parents': [parentId],
    };

    final response = await _httpClient.post(
      uri,
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json; charset=utf-8',
      },
      body: jsonEncode(body),
    );

    if (response.statusCode != 200 && response.statusCode != 201) {
      _throwForStatus(response.statusCode, 'createFolder($name)', response.body);
    }

    final json = jsonDecode(response.body) as Map<String, dynamic>;
    return _parseFileMetadata(json, explicitPath: relativePath);
  }

  Future<Uri> _initiateResumableUpload({
    required String? existingFileId,
    required String parentId,
    required String name,
    required String contentType,
  }) async {
    final token = await _oauthClient.getValidAccessToken();
    final isUpdate = existingFileId != null;
    final uri = isUpdate
        ? Uri.parse(
            '$_driveUploadBase/files/$existingFileId?uploadType=resumable&fields=$_fileFields',
          )
        : Uri.parse(
            '$_driveUploadBase/files?uploadType=resumable&fields=$_fileFields',
          );

    final metadataBody = isUpdate
        ? {'name': name}
        : {
            'name': name,
            'parents': [parentId],
          };

    final headers = {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json; charset=utf-8',
      'X-Upload-Content-Type': contentType,
    };

    final response = await _sendWithRetry(
      () => isUpdate
          ? _httpClient.patch(
              uri,
              headers: headers,
              body: jsonEncode(metadataBody),
            )
          : _httpClient.post(
              uri,
              headers: headers,
              body: jsonEncode(metadataBody),
            ),
    );

    if (response.statusCode != 200 && response.statusCode != 201) {
      _throwForStatus(
        response.statusCode,
        'initiateResumableUpload($name)',
        response.body,
      );
    }

    final location = response.headers['location'];
    if (location == null || location.isEmpty) {
      throw const StorageNetworkException(
        'Google Drive resumable upload did not return a Location header.',
      );
    }
    return Uri.parse(location);
  }

  /// Streams chunks to Google Drive's resumable upload session using the
  /// user-configured chunk size (default 16 MiB, up to 2 GiB) without
  /// pre-allocating unused RAM for small files.
  Future<RemoteFileMetadata> _uploadChunksToSession({
    required Uri sessionUri,
    required String remotePath,
    required Stream<List<int>> dataStream,
    required String contentType,
  }) async {
    final chunkSize = _effectiveChunkSize;
    final builder = BytesBuilder(copy: false);
    Uint8List? pendingChunk;
    var uploadedBytes = 0;

    await for (final data in dataStream) {
      final bytes = data is Uint8List ? data : Uint8List.fromList(data);
      var dataOffset = 0;
      while (dataOffset < bytes.length) {
        final space = chunkSize - builder.length;
        final remaining = bytes.length - dataOffset;
        final toTake = remaining < space ? remaining : space;
        if (dataOffset == 0 && toTake == bytes.length) {
          builder.add(bytes);
        } else {
          builder.add(Uint8List.sublistView(bytes, dataOffset, dataOffset + toTake));
        }
        dataOffset += toTake;

        if (builder.length == chunkSize) {
          if (pendingChunk != null) {
            await _putChunk(
              sessionUri: sessionUri,
              chunk: pendingChunk,
              startByte: uploadedBytes,
              totalBytes: null,
              contentType: contentType,
            );
            uploadedBytes += pendingChunk.length;
          }
          pendingChunk = builder.takeBytes();
        }
      }
    }

    // Flush penultimate full chunk if there is a trailing partial chunk.
    if (pendingChunk != null && builder.length > 0) {
      await _putChunk(
        sessionUri: sessionUri,
        chunk: pendingChunk,
        startByte: uploadedBytes,
        totalBytes: null,
        contentType: contentType,
      );
      uploadedBytes += pendingChunk.length;
      pendingChunk = null;
    }

    final finalChunk = pendingChunk ?? builder.takeBytes();

    final totalBytes = uploadedBytes + finalChunk.length;
    final response = await _putChunk(
      sessionUri: sessionUri,
      chunk: finalChunk,
      startByte: uploadedBytes,
      totalBytes: totalBytes,
      contentType: contentType,
    );

    final json = jsonDecode(response.body) as Map<String, dynamic>;
    return _parseFileMetadata(json, explicitPath: remotePath);
  }

  Future<http.Response> _putChunk({
    required Uri sessionUri,
    required Uint8List chunk,
    required int startByte,
    required int? totalBytes,
    required String contentType,
  }) async {
    final headers = <String, String>{
      'Content-Type': contentType,
    };

    if (chunk.isNotEmpty) {
      final endByte = startByte + chunk.length - 1;
      final totalLabel = totalBytes?.toString() ?? '*';
      headers['Content-Range'] = 'bytes $startByte-$endByte/$totalLabel';
    } else if (totalBytes == 0) {
      headers['Content-Range'] = 'bytes */0';
    }

    final response = await _sendWithRetry(
      () => _httpClient.put(
        sessionUri,
        headers: headers,
        body: chunk,
      ),
    );

    final isIntermediate = totalBytes == null;
    if (isIntermediate) {
      if (response.statusCode != 308 &&
          response.statusCode != 200 &&
          response.statusCode != 201) {
        _throwForStatus(
          response.statusCode,
          'uploadChunk($startByte)',
          response.body,
        );
      }
    } else {
      if (response.statusCode != 200 && response.statusCode != 201) {
        _throwForStatus(
          response.statusCode,
          'uploadFinalChunk($startByte)',
          response.body,
        );
      }
    }

    return response;
  }

  Future<List<RemoteFileMetadata>> _queryFiles(
    String query, {
    required String parentRelativePath,
  }) async {
    final results = <RemoteFileMetadata>[];
    String? pageToken;

    do {
      final token = await _oauthClient.getValidAccessToken();
      final params = <String, String>{
        'q': query,
        'fields': 'nextPageToken,files($_fileFields)',
        'spaces': 'drive',
        'pageSize': '1000',
      };
      if (pageToken != null && pageToken.isNotEmpty) {
        params['pageToken'] = pageToken;
      }

      final uri = Uri.parse('$_driveApiBase/files').replace(
        queryParameters: params,
      );

      final response = await _sendWithRetry(
        () => _httpClient.get(
          uri,
          headers: {'Authorization': 'Bearer $token'},
        ),
      );

      if (response.statusCode != 200) {
        _throwForStatus(response.statusCode, 'listFiles', response.body);
      }

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final rawFiles = (decoded['files'] as List<dynamic>? ?? const []);
      results.addAll(
        rawFiles.cast<Map<String, dynamic>>().map(
              (item) => _parseFileMetadata(
                item,
                parentRelativePath: parentRelativePath,
              ),
            ),
      );
      pageToken = decoded['nextPageToken'] as String?;
    } while (pageToken != null && pageToken.isNotEmpty);

    return results;
  }

  Future<String> _resolveDirectoryId(String? directoryPath) async {
    if (_vaultFolderId == null || _blobsFolderId == null) {
      await ensureVaultFolder();
    }
    final normalized = _normalizePath(directoryPath ?? '');
    if (normalized.isEmpty) {
      return _vaultFolderId!;
    }
    if (normalized == VaultRemotePaths.blobsFolderName) {
      return _blobsFolderId!;
    }
    throw StorageNotFoundException(
      'Unsupported vault directory path: $directoryPath',
    );
  }

  Future<(String parentId, String name)> _resolveParentAndName(
    String remotePath,
  ) async {
    final normalized = _normalizePath(remotePath);
    if (normalized.isEmpty) {
      throw ArgumentError.value(remotePath, 'remotePath', 'Must not be empty.');
    }

    final segments = normalized.split('/');
    if (segments.length == 1) {
      final parentId = await _resolveDirectoryId(null);
      return (parentId, segments.single);
    }
    if (segments.length == 2 && segments.first == VaultRemotePaths.blobsFolderName) {
      final parentId = await _resolveDirectoryId(VaultRemotePaths.blobsFolderName);
      return (parentId, segments[1]);
    }
    throw StorageNotFoundException(
      'Unsupported vault file path: $remotePath',
    );
  }

  RemoteFileMetadata _parseFileMetadata(
    Map<String, dynamic> json, {
    String? explicitPath,
    String parentRelativePath = '',
  }) {
    final id = json['id'] as String;
    final name = json['name'] as String;
    final mimeType = json['mimeType'] as String?;
    final sizeRaw = json['size'];
    final size = sizeRaw is int
        ? sizeRaw
        : (sizeRaw is String ? int.tryParse(sizeRaw) ?? 0 : 0);
    final modifiedStr = json['modifiedTime'] as String?;
    final modifiedAt = modifiedStr != null
        ? DateTime.parse(modifiedStr).toUtc()
        : DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

    // Combine version and md5Checksum into a reliable ETag for conflict detection.
    final version = json['version']?.toString();
    final md5 = json['md5Checksum'] as String?;
    final etag = (version != null && md5 != null)
        ? 'v$version:$md5'
        : (version != null ? 'v$version' : md5);

    final path = explicitPath ??
        (parentRelativePath.isEmpty ? name : '$parentRelativePath/$name');

    return RemoteFileMetadata(
      id: id,
      path: path,
      name: name,
      size: size,
      modifiedAt: modifiedAt,
      etag: etag,
      mimeType: mimeType,
      isFolder: mimeType == _folderMimeType,
    );
  }

  Never _throwForStatus(int statusCode, String operation, String body) {
    if (statusCode == 401 || statusCode == 403) {
      throw StorageAuthException(
        'Google Drive $operation unauthorized (HTTP $statusCode).',
        body,
      );
    }
    if (statusCode == 404) {
      throw StorageNotFoundException(
        'Google Drive $operation resource not found (HTTP 404).',
        body,
      );
    }
    if (statusCode == 412) {
      throw StorageConflictException(
        'Google Drive $operation precondition failed (HTTP 412).',
        body,
      );
    }
    throw StorageNetworkException(
      'Google Drive $operation failed (HTTP $statusCode).',
      statusCode: statusCode,
      cause: body,
    );
  }

  String _normalizePath(String path) =>
      path.trim().replaceAll(RegExp(r'^/+|/+$'), '');

  String _dirname(String path) {
    final normalized = _normalizePath(path);
    final idx = normalized.lastIndexOf('/');
    return idx == -1 ? '' : normalized.substring(0, idx);
  }

  String _escapeDriveQueryValue(String value) =>
      value.replaceAll(r'\', r'\\').replaceAll("'", r"\'");
}
