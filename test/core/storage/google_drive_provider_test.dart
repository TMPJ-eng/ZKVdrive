import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zkvdrive/core/storage/storage.dart';

void main() {
  group('GoogleOAuthPkceClient', () {
    test('requests exclusively drive.file scope with S256 PKCE and no client_secret', () async {
      Uri? capturedAuthUrl;
      Map<String, String>? capturedTokenBody;

      final mockHttp = MockClient((request) async {
        if (request.url.toString() == 'https://oauth2.googleapis.com/token') {
          capturedTokenBody = Uri.splitQueryString(request.body);
          return http.Response(
            jsonEncode({
              'access_token': 'ya29.test-access-token',
              'refresh_token': '1//test-refresh-token',
              'expires_in': 3600,
              'scope': GoogleOAuthPkceClient.driveFileScope,
              'token_type': 'Bearer',
            }),
            200,
          );
        }
        if (request.url.toString() == 'https://oauth2.googleapis.com/revoke') {
          return http.Response('', 200);
        }
        return http.Response('Not found', 404);
      });

      final oauth = GoogleOAuthPkceClient(
        clientId: 'test-client-id.apps.googleusercontent.com',
        redirectUri: Uri.parse('http://127.0.0.1:8765/callback'),
        httpClient: mockHttp,
        authorizer: (authUrl, redirectUri) async {
          capturedAuthUrl = authUrl;
          return 'auth-code-123';
        },
      );

      final tokens = await oauth.signIn();

      expect(tokens.accessToken, equals('ya29.test-access-token'));
      expect(oauth.isAuthenticated, isTrue);

      // Verify minimal drive.file scope & PKCE parameters in authorization URL
      expect(capturedAuthUrl, isNotNull);
      expect(
        capturedAuthUrl!.queryParameters['scope'],
        equals('https://www.googleapis.com/auth/drive.file'),
      );
      expect(
        capturedAuthUrl!.queryParameters['code_challenge_method'],
        equals('S256'),
      );
      final codeChallenge = capturedAuthUrl!.queryParameters['code_challenge']!;

      // Verify token exchange uses PKCE code_verifier and NEVER sends client_secret
      expect(capturedTokenBody, isNotNull);
      expect(capturedTokenBody!.containsKey('client_secret'), isFalse);
      expect(capturedTokenBody!['code'], equals('auth-code-123'));
      final codeVerifier = capturedTokenBody!['code_verifier']!;
      expect(
        GoogleOAuthPkceClient.computeCodeChallenge(codeVerifier),
        equals(codeChallenge),
      );

      await oauth.signOut();
      expect(oauth.isAuthenticated, isFalse);
    });
  });

  group('GoogleDriveProvider', () {
    test('creates ZKVdrive_Vault/ and blobs/, uploads resumable stream, and downloads bytes', () async {
      final storedBytes = <String, Uint8List>{};
      final mockHttp = MockClient((request) async {
        // Token exchange
        if (request.url.host == 'oauth2.googleapis.com') {
          return http.Response(
            jsonEncode({
              'access_token': 'ya29.token',
              'expires_in': 3600,
            }),
            200,
          );
        }

        // Drive v3 file queries
        if (request.method == 'GET' &&
            request.url.path == '/drive/v3/files') {
          final q = request.url.queryParameters['q'] ?? '';
          if (q.contains("name = 'vault.json'") && storedBytes.containsKey('file_vault')) {
            return http.Response(
              jsonEncode({
                'files': [
                  {
                    'id': 'file_vault',
                    'name': 'vault.json',
                    'mimeType': 'application/json',
                    'size': '${storedBytes['file_vault']!.length}',
                    'modifiedTime': '2026-12-14T16:00:00Z',
                    'version': '2',
                    'md5Checksum': 'abc123',
                  },
                ],
              }),
              200,
            );
          }
          return http.Response(jsonEncode({'files': []}), 200);
        }

        // Create folder
        if (request.method == 'POST' &&
            request.url.path == '/drive/v3/files') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final name = body['name'] as String;
          final id = name == VaultRemotePaths.vaultFolderName
              ? 'folder_root_id'
              : 'folder_blobs_id';
          return http.Response(
            jsonEncode({
              'id': id,
              'name': name,
              'mimeType': 'application/vnd.google-apps.folder',
              'modifiedTime': '2026-12-14T16:00:00Z',
            }),
            200,
          );
        }

        // Initiate resumable upload
        if (request.method == 'POST' &&
            request.url.path == '/upload/drive/v3/files') {
          return http.Response(
            '',
            200,
            headers: {
              'location': 'https://www.googleapis.com/upload/session/123',
            },
          );
        }

        // Upload chunk to resumable session
        if (request.method == 'PUT' &&
            request.url.path == '/upload/session/123') {
          storedBytes['file_vault'] = Uint8List.fromList(request.bodyBytes);
          return http.Response(
            jsonEncode({
              'id': 'file_vault',
              'name': 'vault.json',
              'mimeType': 'application/json',
              'size': '${request.bodyBytes.length}',
              'modifiedTime': '2026-12-14T16:00:01Z',
              'version': '2',
              'md5Checksum': 'abc123',
            }),
            200,
          );
        }

        // Strongly-consistent direct file metadata lookup (files.get)
        if (request.method == 'GET' &&
            request.url.path == '/drive/v3/files/file_vault' &&
            request.url.queryParameters['alt'] != 'media') {
          if (!storedBytes.containsKey('file_vault')) {
            return http.Response('Not found', 404);
          }
          return http.Response(
            jsonEncode({
              'id': 'file_vault',
              'name': 'vault.json',
              'mimeType': 'application/json',
              'size': '${storedBytes['file_vault']!.length}',
              'modifiedTime': '2026-12-14T16:00:01Z',
              'version': '2',
              'md5Checksum': 'abc123',
              'trashed': false,
            }),
            200,
          );
        }

        // Download file media
        if (request.method == 'GET' &&
            request.url.path == '/drive/v3/files/file_vault' &&
            request.url.queryParameters['alt'] == 'media') {
          return http.Response.bytes(storedBytes['file_vault']!, 200);
        }

        // Delete file
        if (request.method == 'DELETE' &&
            request.url.path == '/drive/v3/files/file_vault') {
          storedBytes.remove('file_vault');
          return http.Response('', 204);
        }

        return http.Response('Unexpected request: ${request.method} ${request.url}', 500);
      });

      final oauth = GoogleOAuthPkceClient(
        clientId: 'client-id',
        redirectUri: Uri.parse('http://127.0.0.1:8765/cb'),
        httpClient: mockHttp,
        authorizer: (_, _) async => 'code-1',
      );

      final provider = GoogleDriveProvider(
        oauthClient: oauth,
        httpClient: mockHttp,
      );

      await provider.connect();
      final root = await provider.ensureVaultFolder();
      expect(root.id, equals('folder_root_id'));
      expect(root.name, equals('ZKVdrive_Vault'));

      final payload = Uint8List.fromList(utf8.encode('{"version":1}'));
      final uploaded = await provider.uploadStream(
        remotePath: VaultRemotePaths.vaultConfig,
        dataStream: Stream.value(payload),
        contentType: 'application/json',
      );
      expect(uploaded.id, equals('file_vault'));
      expect(uploaded.etag, equals('v2:abc123'));

      final downloaded = BytesBuilder();
      await for (final chunk in provider.downloadStream(VaultRemotePaths.vaultConfig)) {
        downloaded.add(chunk);
      }
      expect(downloaded.takeBytes(), equals(payload));

      await provider.deleteFile(VaultRemotePaths.vaultConfig);
      expect(await provider.getFileMetadata(VaultRemotePaths.vaultConfig), isNull);
    });
  });
}
