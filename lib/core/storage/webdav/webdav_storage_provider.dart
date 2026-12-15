import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../cloud_storage_provider.dart';
import '../remote_file_metadata.dart';
import '../storage_exceptions.dart';

/// Standard RFC 4918 WebDAV [CloudStorageProvider] supporting Nextcloud,
/// ownCloud, Synology NAS, kDrive, Koofr, Hetzner Storage Box, and any
/// self-hosted WebDAV server.
///
/// Security guarantees:
/// - Enforces HTTPS for all public hosts (`http://` is permitted ONLY for
///   local loopback / private LAN / `.local` addresses).
/// - Stores all vault data strictly inside `ZKVdrive_Vault/` (with `blobs/`).
/// - Rejects path traversal (`..`, `.`, `\`, null bytes) on every path.
/// - Supports optimistic concurrency control via `If-Match` / `ETag`.
class WebDavStorageProvider implements CloudStorageProvider {
  WebDavStorageProvider({
    required Uri baseUrl,
    required String username,
    required String password,
    http.Client? httpClient,
  })  : _baseUrl = _validateAndNormalizeBaseUrl(baseUrl),
        // ignore: prefer_initializing_formals
        _username = username,
        // ignore: prefer_initializing_formals
        _password = password,
        _httpClient = httpClient ?? http.Client();

  final Uri _baseUrl;
  final String _username;
  final String _password;
  final http.Client _httpClient;

  bool _connected = false;
  bool _vaultFolderReady = false;

  @override
  String get providerId => 'webdav';

  @override
  bool get isConnected => _connected;

  Uri get baseUrl => _baseUrl;

  Map<String, String> get _authHeaders {
    final headers = <String, String>{
      'User-Agent': 'ZKVdrive',
    };
    if (_username.isNotEmpty || _password.isNotEmpty) {
      final creds = base64Encode(utf8.encode('$_username:$_password'));
      headers['Authorization'] = 'Basic $creds';
    }
    return headers;
  }

  /// Validates that [raw] uses `https://` (or `http://` strictly for local /
  /// private LAN hosts) and normalizes a trailing slash.
  static Uri _validateAndNormalizeBaseUrl(Uri raw) {
    final scheme = raw.scheme.toLowerCase();
    if (scheme != 'https' && scheme != 'http') {
      throw const StorageAuthException(
        'WebDAV URL must use https:// (or http:// on a local network).',
      );
    }
    if (raw.host.isEmpty) {
      throw const StorageAuthException('WebDAV URL must include a host.');
    }
    if (scheme == 'http' && !_isPrivateOrLocalHost(raw.host)) {
      throw const StorageAuthException(
        'Cleartext http:// is only allowed for localhost or private LAN '
        'addresses. Use https:// for public WebDAV servers.',
      );
    }
    final normalizedPath =
        raw.path.endsWith('/') ? raw.path : '${raw.path}/';
    return raw.replace(path: normalizedPath, query: null, fragment: null);
  }

  static bool _isPrivateOrLocalHost(String host) {
    final lower = host.toLowerCase();
    if (lower == 'localhost' || lower.endsWith('.local')) {
      return true;
    }
    // Strip IPv6 brackets if present (e.g. "[::1]").
    final normalized = (lower.startsWith('[') && lower.endsWith(']'))
        ? lower.substring(1, lower.length - 1)
        : lower;
    final ip = InternetAddress.tryParse(normalized);
    if (ip == null) {
      // Public hostnames (including deceptive ones like "10.attacker.com" or
      // "192.168.evil.org") are NOT private IPs and must use HTTPS.
      return false;
    }
    if (ip.isLoopback || ip.isLinkLocal) return true;
    final bytes = ip.rawAddress;
    if (ip.type == InternetAddressType.IPv4 && bytes.length == 4) {
      // 10.0.0.0/8
      if (bytes[0] == 10) return true;
      // 172.16.0.0/12
      if (bytes[0] == 172 && bytes[1] >= 16 && bytes[1] <= 31) return true;
      // 192.168.0.0/16
      if (bytes[0] == 192 && bytes[1] == 168) return true;
      return false;
    }
    if (ip.type == InternetAddressType.IPv6 && bytes.length == 16) {
      // Unique local addresses fc00::/7
      if ((bytes[0] & 0xfe) == 0xfc) return true;
      return false;
    }
    return false;
  }

  @override
  Future<void> connect() async {
    final req = http.Request('PROPFIND', _baseUrl)
      ..headers.addAll(_authHeaders)
      ..headers['Depth'] = '0';

    final http.StreamedResponse resp;
    try {
      resp = await _httpClient.send(req);
      await resp.stream.drain<void>();
    } catch (e) {
      throw StorageNetworkException('Could not reach WebDAV server.', cause: e);
    }

    if (resp.statusCode == 401 || resp.statusCode == 403) {
      throw StorageAuthException(
        'WebDAV authentication failed (HTTP ${resp.statusCode}).',
      );
    }
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw StorageNetworkException(
        'WebDAV server returned HTTP ${resp.statusCode} on PROPFIND.',
      );
    }

    _connected = true;
  }

  @override
  Future<void> disconnect() async {
    _connected = false;
    _vaultFolderReady = false;
  }

  @override
  Future<RemoteFileMetadata> ensureVaultFolder() async {
    _requireConnected();
    final vaultUri = _resolveVaultDirUri();
    final blobsUri = _resolveBlobsDirUri();

    await _mkcolIfNeeded(vaultUri);
    await _mkcolIfNeeded(blobsUri);
    _vaultFolderReady = true;

    return RemoteFileMetadata(
      id: VaultRemotePaths.vaultFolderName,
      name: VaultRemotePaths.vaultFolderName,
      path: '',
      size: 0,
      modifiedAt: DateTime.now().toUtc(),
      isFolder: true,
    );
  }

  @override
  Future<List<RemoteFileMetadata>> listFiles({String? directoryPath}) async {
    await _ensureReady();
    final targetUri = directoryPath == null || directoryPath.trim().isEmpty
        ? _resolveVaultDirUri()
        : _resolveRemoteUri(directoryPath, isDirectory: true);

    final req = http.Request('PROPFIND', targetUri)
      ..headers.addAll(_authHeaders)
      ..headers['Depth'] = '1';

    final http.StreamedResponse streamed;
    try {
      streamed = await _httpClient.send(req);
    } catch (e) {
      throw StorageNetworkException('WebDAV PROPFIND failed.', cause: e);
    }

    final body = await streamed.stream.bytesToString();
    if (streamed.statusCode == 401 || streamed.statusCode == 403) {
      throw StorageAuthException(
        'WebDAV unauthorized (HTTP ${streamed.statusCode}).',
      );
    }
    if (streamed.statusCode == 404) {
      return const [];
    }
    if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
      throw StorageNetworkException(
        'WebDAV PROPFIND failed with HTTP ${streamed.statusCode}.',
      );
    }

    return _parsePropfindEntries(
      body,
      requestPath: targetUri.path,
      parentPrefix: directoryPath == null || directoryPath.trim().isEmpty
          ? ''
          : _normalizePath(directoryPath),
    );
  }

  @override
  Future<RemoteFileMetadata?> getFileMetadata(String remotePath) async {
    await _ensureReady();
    final normalized = _normalizePath(remotePath);
    final uri = _resolveRemoteUri(normalized);

    final req = http.Request('PROPFIND', uri)
      ..headers.addAll(_authHeaders)
      ..headers['Depth'] = '0';

    final http.StreamedResponse streamed;
    try {
      streamed = await _httpClient.send(req);
    } catch (e) {
      throw StorageNetworkException('WebDAV metadata lookup failed.', cause: e);
    }

    final body = await streamed.stream.bytesToString();
    if (streamed.statusCode == 404) {
      return null;
    }
    if (streamed.statusCode == 401 || streamed.statusCode == 403) {
      throw StorageAuthException(
        'WebDAV unauthorized (HTTP ${streamed.statusCode}).',
      );
    }
    if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
      throw StorageNetworkException(
        'WebDAV PROPFIND failed with HTTP ${streamed.statusCode}.',
      );
    }

    final entries = _parsePropfindEntries(
      body,
      requestPath: '',
      parentPrefix: normalized.contains('/')
          ? normalized.substring(0, normalized.lastIndexOf('/'))
          : '',
      includeSelf: true,
    );
    if (entries.isEmpty) return null;
    final first = entries.first;
    final name = normalized.split('/').last;
    return RemoteFileMetadata(
      id: normalized,
      name: name,
      path: normalized,
      size: first.size,
      modifiedAt: first.modifiedAt,
      etag: first.etag,
      isFolder: first.isFolder,
    );
  }

  @override
  Future<RemoteFileMetadata> uploadStream({
    required String remotePath,
    required Stream<List<int>> dataStream,
    int? contentLength,
    String contentType = 'application/octet-stream',
    String? expectedEtag,
  }) async {
    await _ensureReady();
    final normalized = _normalizePath(remotePath);
    final uri = _resolveRemoteUri(normalized);

    // Pre-check ETag when caller requests optimistic concurrency control.
    if (expectedEtag != null) {
      final current = await getFileMetadata(normalized);
      if (current != null &&
          current.etag != null &&
          _cleanEtag(current.etag!) != _cleanEtag(expectedEtag)) {
        throw StorageConflictException(
          'Remote ETag mismatch for $normalized '
          '(expected $expectedEtag, found ${current.etag}).',
        );
      }
    }

    final request = http.StreamedRequest('PUT', uri)
      ..headers.addAll(_authHeaders)
      ..headers['Content-Type'] = contentType;
    if (contentLength != null) {
      request.contentLength = contentLength;
    }
    if (expectedEtag != null) {
      request.headers['If-Match'] = expectedEtag;
    }

    final responseFuture = _httpClient.send(request);
    var totalSent = 0;
    try {
      await for (final chunk in dataStream) {
        totalSent += chunk.length;
        request.sink.add(chunk);
      }
      await request.sink.close();
    } catch (e) {
      try {
        await request.sink.close();
      } catch (_) {}
      throw StorageNetworkException('Error streaming upload to WebDAV.', cause: e);
    }

    final http.StreamedResponse resp;
    try {
      resp = await responseFuture;
      await resp.stream.drain<void>();
    } catch (e) {
      throw StorageNetworkException('WebDAV PUT failed.', cause: e);
    }

    if (resp.statusCode == 412) {
      throw StorageConflictException(
        'WebDAV precondition failed (HTTP 412) while uploading $normalized.',
      );
    }
    if (resp.statusCode == 401 || resp.statusCode == 403) {
      throw StorageAuthException(
        'WebDAV unauthorized (HTTP ${resp.statusCode}).',
      );
    }
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw StorageNetworkException(
        'WebDAV PUT failed with HTTP ${resp.statusCode}.',
      );
    }

    final responseEtag = resp.headers['etag'];
    if (responseEtag != null && responseEtag.isNotEmpty) {
      return RemoteFileMetadata(
        id: normalized,
        name: normalized.split('/').last,
        path: normalized,
        size: totalSent,
        modifiedAt: DateTime.now().toUtc(),
        etag: responseEtag,
      );
    }

    // Some WebDAV servers omit ETag in the PUT response; fetch via PROPFIND.
    final refreshed = await getFileMetadata(normalized);
    if (refreshed != null) return refreshed;

    return RemoteFileMetadata(
      id: normalized,
      name: normalized.split('/').last,
      path: normalized,
      size: totalSent,
      modifiedAt: DateTime.now().toUtc(),
    );
  }

  @override
  Stream<Uint8List> downloadStream(String remotePath) async* {
    await _ensureReady();
    final normalized = _normalizePath(remotePath);
    final uri = _resolveRemoteUri(normalized);

    final req = http.Request('GET', uri)..headers.addAll(_authHeaders);
    final http.StreamedResponse resp;
    try {
      resp = await _httpClient.send(req);
    } catch (e) {
      throw StorageNetworkException('WebDAV GET failed.', cause: e);
    }

    if (resp.statusCode == 404) {
      await resp.stream.drain<void>();
      throw StorageNotFoundException('WebDAV file not found: $normalized');
    }
    if (resp.statusCode == 401 || resp.statusCode == 403) {
      await resp.stream.drain<void>();
      throw StorageAuthException(
        'WebDAV unauthorized (HTTP ${resp.statusCode}).',
      );
    }
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      await resp.stream.drain<void>();
      throw StorageNetworkException(
        'WebDAV GET failed with HTTP ${resp.statusCode}.',
      );
    }

    await for (final chunk in resp.stream) {
      yield chunk is Uint8List ? chunk : Uint8List.fromList(chunk);
    }
  }

  @override
  Future<void> deleteFile(String remotePath) async {
    await _ensureReady();
    final normalized = _normalizePath(remotePath);
    final uri = _resolveRemoteUri(normalized);

    final req = http.Request('DELETE', uri)..headers.addAll(_authHeaders);
    final http.StreamedResponse resp;
    try {
      resp = await _httpClient.send(req);
      await resp.stream.drain<void>();
    } catch (e) {
      throw StorageNetworkException('WebDAV DELETE failed.', cause: e);
    }

    if (resp.statusCode == 404) {
      throw StorageNotFoundException('WebDAV file not found: $normalized');
    }
    if (resp.statusCode == 401 || resp.statusCode == 403) {
      throw StorageAuthException(
        'WebDAV unauthorized (HTTP ${resp.statusCode}).',
      );
    }
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw StorageNetworkException(
        'WebDAV DELETE failed with HTTP ${resp.statusCode}.',
      );
    }
  }

  Future<void> _ensureReady() async {
    _requireConnected();
    if (!_vaultFolderReady) {
      await ensureVaultFolder();
    }
  }

  void _requireConnected() {
    if (!_connected) {
      throw const StorageAuthException(
        'WebDAV provider is not connected. Call connect() first.',
      );
    }
  }

  Future<void> _mkcolIfNeeded(Uri dirUri) async {
    final req = http.Request('MKCOL', dirUri)..headers.addAll(_authHeaders);
    final http.StreamedResponse resp;
    try {
      resp = await _httpClient.send(req);
      await resp.stream.drain<void>();
    } catch (e) {
      throw StorageNetworkException('WebDAV MKCOL failed.', cause: e);
    }

    // 201 Created = newly created; 405 Method Not Allowed / 301 / 200 = already exists.
    if (resp.statusCode == 201 ||
        resp.statusCode == 200 ||
        resp.statusCode == 204 ||
        resp.statusCode == 301 ||
        resp.statusCode == 405) {
      return;
    }
    if (resp.statusCode == 401 || resp.statusCode == 403) {
      throw StorageAuthException(
        'WebDAV unauthorized on MKCOL (HTTP ${resp.statusCode}).',
      );
    }
    throw StorageNetworkException(
      'WebDAV MKCOL failed with HTTP ${resp.statusCode}.',
    );
  }

  Uri _resolveVaultDirUri() {
    return _baseUrl.resolve('${VaultRemotePaths.vaultFolderName}/');
  }

  Uri _resolveBlobsDirUri() {
    return _resolveVaultDirUri().resolve('${VaultRemotePaths.blobsFolderName}/');
  }

  Uri _resolveRemoteUri(String remotePath, {bool isDirectory = false}) {
    final normalized = _normalizePath(remotePath);
    final segments = normalized.split('/');
    for (final seg in segments) {
      if (seg.isEmpty ||
          seg == '.' ||
          seg == '..' ||
          seg.contains(r'\') ||
          seg.contains('\x00')) {
        throw StorageNotFoundException(
          'Invalid or unsafe WebDAV path: $remotePath',
        );
      }
    }
    final encoded = segments.map(Uri.encodeComponent).join('/');
    final suffix = isDirectory ? '$encoded/' : encoded;
    return _resolveVaultDirUri().resolve(suffix);
  }

  String _normalizePath(String path) {
    var clean = path.trim();
    while (clean.startsWith('/')) {
      clean = clean.substring(1);
    }
    while (clean.endsWith('/')) {
      clean = clean.substring(0, clean.length - 1);
    }
    return clean;
  }

  static String _cleanEtag(String etag) =>
      etag.trim().replaceAll('"', '').replaceFirst('W/', '');

  /// Parses an RFC 4918 `multistatus` XML body into [RemoteFileMetadata] items.
  static List<RemoteFileMetadata> _parsePropfindEntries(
    String xml, {
    required String requestPath,
    required String parentPrefix,
    bool includeSelf = false,
  }) {
    final results = <RemoteFileMetadata>[];
    final responseRegex = RegExp(
      r'<(?:[a-zA-Z0-9_-]+:)?response\b[^>]*>([\s\S]*?)</(?:[a-zA-Z0-9_-]+:)?response>',
      caseSensitive: false,
    );

    final normReqPath = _stripTrailingSlash(Uri.decodeFull(requestPath));

    for (final match in responseRegex.allMatches(xml)) {
      final block = match.group(1) ?? '';
      final hrefRaw = _extractTagText(block, 'href');
      if (hrefRaw == null || hrefRaw.isEmpty) continue;

      final decodedHref = _stripTrailingSlash(Uri.decodeFull(hrefRaw));
      if (!includeSelf && decodedHref == normReqPath) {
        continue;
      }

      final isCollection = RegExp(
        r'<(?:[a-zA-Z0-9_-]+:)?collection\b',
        caseSensitive: false,
      ).hasMatch(block);

      final name = decodedHref.split('/').where((s) => s.isNotEmpty).isEmpty
          ? ''
          : decodedHref.split('/').where((s) => s.isNotEmpty).last;
      if (name.isEmpty) continue;

      final sizeStr = _extractTagText(block, 'getcontentlength');
      final size = int.tryParse(sizeStr?.trim() ?? '') ?? 0;

      final etag = _extractTagText(block, 'getetag')?.trim();
      final lastModRaw = _extractTagText(block, 'getlastmodified')?.trim();
      final modifiedAt = _parseWebDavDate(lastModRaw);

      final relPath = parentPrefix.isEmpty ? name : '$parentPrefix/$name';
      results.add(
        RemoteFileMetadata(
          id: relPath,
          name: name,
          path: relPath,
          size: size,
          modifiedAt: modifiedAt,
          etag: etag,
          isFolder: isCollection,
        ),
      );
    }

    return results;
  }

  static String? _extractTagText(String xml, String localName) {
    final regex = RegExp(
      '<([a-zA-Z0-9_-]+:)?$localName\\b[^>]*>([\\s\\S]*?)</([a-zA-Z0-9_-]+:)?$localName>',
      caseSensitive: false,
    );
    final m = regex.firstMatch(xml);
    final raw = m?.group(2)?.trim();
    if (raw == null) return null;
    return _decodeXmlEntities(raw);
  }

  static String _decodeXmlEntities(String value) {
    return value
        .replaceAll('&quot;', '"')
        .replaceAll('&apos;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&amp;', '&');
  }

  static String _stripTrailingSlash(String path) {
    var p = path.trim();
    while (p.length > 1 && p.endsWith('/')) {
      p = p.substring(0, p.length - 1);
    }
    return p;
  }

  static DateTime _parseWebDavDate(String? raw) {
    if (raw == null || raw.isEmpty) return DateTime.now().toUtc();
    final iso = DateTime.tryParse(raw);
    if (iso != null) return iso.toUtc();
    try {
      return HttpDate.parse(raw).toUtc();
    } catch (_) {
      return DateTime.now().toUtc();
    }
  }
}
