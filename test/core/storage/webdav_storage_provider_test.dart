import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zkvdrive/core/storage/storage.dart';

void main() {
  group('WebDavStorageProvider', () {
    test('enforces HTTPS for public hosts and allows http:// only for LAN/localhost', () {
      expect(
        () => WebDavStorageProvider(
          baseUrl: Uri.parse('http://cloud.example.com/dav/'),
          username: 'alice',
          password: 'secret',
        ),
        throwsA(isA<StorageAuthException>()),
      );

      // HTTPS public host succeeds
      final httpsProvider = WebDavStorageProvider(
        baseUrl: Uri.parse('https://cloud.example.com/remote.php/dav/files/alice'),
        username: 'alice',
        password: 'secret',
      );
      expect(httpsProvider.baseUrl.path, equals('/remote.php/dav/files/alice/'));

      // Private LAN HTTP host succeeds (e.g. local Synology NAS)
      final lanProvider = WebDavStorageProvider(
        baseUrl: Uri.parse('http://192.168.1.42:5005/vault'),
        username: 'nas',
        password: 'secret',
      );
      expect(lanProvider.baseUrl.path, equals('/vault/'));
    });

    test('connects, creates vault folders, uploads, lists, downloads, detects 412 conflict, and deletes', () async {
      final files = <String, ({Uint8List bytes, String etag})>{};
      final mkcols = <String>[];

      final mockClient = MockClient.streaming((request, bodyStream) async {
        final auth = request.headers['authorization'] ?? '';
        final expectedAuth =
            'Basic ${base64Encode(utf8.encode('alice:app-pass-123'))}';
        if (auth != expectedAuth) {
          return http.StreamedResponse(const Stream.empty(), 401);
        }

        final path = request.url.path;
        if (request.method == 'PROPFIND') {
          final depth = request.headers['depth'] ?? '0';
          if (depth == '0' && path == '/dav/') {
            return http.StreamedResponse(
              Stream.value(utf8.encode('<d:multistatus xmlns:d="DAV:"></d:multistatus>')),
              207,
            );
          }
          if (depth == '0') {
            final item = files[path];
            if (item == null) {
              return http.StreamedResponse(const Stream.empty(), 404);
            }
            final xml = '''
<d:multistatus xmlns:d="DAV:">
  <d:response>
    <d:href>$path</d:href>
    <d:propstat>
      <d:prop>
        <d:getcontentlength>${item.bytes.length}</d:getcontentlength>
        <d:getetag>${item.etag}</d:getetag>
        <d:getlastmodified>Mon, 14 Dec 2026 20:00:00 GMT</d:getlastmodified>
      </d:prop>
    </d:propstat>
  </d:response>
</d:multistatus>''';
            return http.StreamedResponse(Stream.value(utf8.encode(xml)), 207);
          }
          // Depth 1 listing
          final buf = StringBuffer('<d:multistatus xmlns:d="DAV:">');
          buf.write('<d:response><d:href>$path</d:href></d:response>');
          for (final entry in files.entries) {
            if (entry.key.startsWith(path) && entry.key != path) {
              buf.write('''
<d:response>
  <d:href>${entry.key}</d:href>
  <d:propstat><d:prop>
    <d:getcontentlength>${entry.value.bytes.length}</d:getcontentlength>
    <d:getetag>${entry.value.etag}</d:getetag>
  </d:prop></d:propstat>
</d:response>''');
            }
          }
          buf.write('</d:multistatus>');
          return http.StreamedResponse(
            Stream.value(utf8.encode(buf.toString())),
            207,
          );
        }

        if (request.method == 'MKCOL') {
          mkcols.add(path);
          return http.StreamedResponse(const Stream.empty(), 201);
        }

        if (request.method == 'PUT') {
          final ifMatch = request.headers['if-match'];
          final existing = files[path];
          if (ifMatch != null && existing != null && existing.etag != ifMatch) {
            return http.StreamedResponse(const Stream.empty(), 412);
          }
          final bodyBytes = await bodyStream.toBytes();
          final nextEtag = '"etag-${files.length + 1}"';
          files[path] = (bytes: bodyBytes, etag: nextEtag);
          return http.StreamedResponse(
            const Stream.empty(),
            201,
            headers: {'etag': nextEtag},
          );
        }

        if (request.method == 'GET') {
          final item = files[path];
          if (item == null) {
            return http.StreamedResponse(const Stream.empty(), 404);
          }
          return http.StreamedResponse(Stream.value(item.bytes), 200);
        }

        if (request.method == 'DELETE') {
          if (files.remove(path) == null) {
            return http.StreamedResponse(const Stream.empty(), 404);
          }
          return http.StreamedResponse(const Stream.empty(), 204);
        }

        return http.StreamedResponse(const Stream.empty(), 405);
      });

      final provider = WebDavStorageProvider(
        baseUrl: Uri.parse('https://cloud.example.com/dav'),
        username: 'alice',
        password: 'app-pass-123',
        httpClient: mockClient,
      );

      await provider.connect();
      expect(provider.isConnected, isTrue);

      await provider.ensureVaultFolder();
      expect(mkcols, contains('/dav/ZKVdrive_Vault/'));
      expect(mkcols, contains('/dav/ZKVdrive_Vault/blobs/'));

      final payload = Uint8List.fromList(utf8.encode('encrypted-webdav-blob'));
      final meta = await provider.uploadStream(
        remotePath: 'index.enc',
        dataStream: Stream.value(payload),
        contentLength: payload.length,
      );
      expect(meta.etag, equals('"etag-1"'));

      // Optimistic concurrency conflict with stale ETag
      await expectLater(
        provider.uploadStream(
          remotePath: 'index.enc',
          dataStream: Stream.value(payload),
          expectedEtag: '"stale-etag"',
        ),
        throwsA(isA<StorageConflictException>()),
      );

      // List & download
      final listed = await provider.listFiles();
      expect(listed.map((e) => e.name), contains('index.enc'));

      final downloaded = await provider.downloadStream('index.enc').fold<List<int>>(
            <int>[],
            (acc, chunk) => acc..addAll(chunk),
          );
      expect(downloaded, equals(payload));

      // Path traversal rejected
      await expectLater(
        provider.getFileMetadata('../etc/passwd'),
        throwsA(isA<StorageNotFoundException>()),
      );

      // Delete
      await provider.deleteFile('index.enc');
      expect(await provider.getFileMetadata('index.enc'), isNull);
    });

    test('rejects deceptive cleartext hostnames starting with private IP prefixes',
        () {
      expect(
        () => WebDavStorageProvider(
          baseUrl: Uri.parse('http://10.attacker.com/dav'),
          username: 'u',
          password: 'p',
        ),
        throwsA(isA<StorageAuthException>()),
      );
      expect(
        () => WebDavStorageProvider(
          baseUrl: Uri.parse('http://192.168.evil.org/dav'),
          username: 'u',
          password: 'p',
        ),
        throwsA(isA<StorageAuthException>()),
      );
      expect(
        () => WebDavStorageProvider(
          baseUrl: Uri.parse('http://172.16.evil.org/dav'),
          username: 'u',
          password: 'p',
        ),
        throwsA(isA<StorageAuthException>()),
      );
      // Actual private RFC 1918 IP is still allowed.
      expect(
        () => WebDavStorageProvider(
          baseUrl: Uri.parse('http://192.168.1.42/dav'),
          username: 'u',
          password: 'p',
        ),
        returnsNormally,
      );
    });
  });
}
