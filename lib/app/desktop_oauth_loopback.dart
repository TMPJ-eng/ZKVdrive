import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/storage/storage.dart';
import 'consolidated_secure_storage.dart';

/// Per-account OAuth token store backed by OS hardware secure storage
/// (`flutter_secure_storage`), allowing multiple Google Drive accounts to stay
/// connected independently without overwriting each other's tokens.
class SecureOAuthTokenStore implements OAuthTokenStore {
  SecureOAuthTokenStore({
    required this.accountId,
    FlutterSecureStorage? storage,
    ConsolidatedSecureStorage? consolidatedStorage,
  }) : _storage = consolidatedStorage ??
            (storage != null
                ? ConsolidatedSecureStorage(
                    backend: FlutterSecureStorageBackend(storage),
                  )
                : ConsolidatedSecureStorage.instance);

  final String accountId;
  final ConsolidatedSecureStorage _storage;
  OAuthTokens? _memoryFallback;

  String get _key => 'zkvdrive_oauth_tokens_$accountId';

  @override
  Future<OAuthTokens?> read() async {
    try {
      final raw = await _storage.read(_key);
      if (raw == null || raw.isEmpty) return _memoryFallback;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return OAuthTokens(
        accessToken: map['accessToken'] as String,
        refreshToken: map['refreshToken'] as String?,
        expiresAt: DateTime.parse(map['expiresAt'] as String).toUtc(),
        scope: map['scope'] as String?,
      );
    } catch (_) {
      return _memoryFallback;
    }
  }

  @override
  Future<void> write(OAuthTokens tokens) async {
    _memoryFallback = tokens;
    final payload = jsonEncode({
      'accessToken': tokens.accessToken,
      'refreshToken': tokens.refreshToken,
      'expiresAt': tokens.expiresAt.toUtc().toIso8601String(),
      'scope': tokens.scope,
    });
    try {
      await _storage.write(_key, payload);
    } catch (_) {
      // Keep tokens in RAM for the current session if OS Keychain denies access.
    }
  }

  @override
  Future<void> clear() async {
    _memoryFallback = null;
    try {
      await _storage.delete(_key);
    } catch (_) {}
  }
}

/// Client-side Desktop OAuth 2.0 PKCE loopback server (`127.0.0.1:<ephemeral>`).
///
/// Opens the user's default system browser on Google's consent page, waits for
/// the local redirect carrying `?code=...&state=...`, verifies `state`, returns
/// the authorization code, and shuts down immediately.
class DesktopOAuthLoopback {
  /// Starts an ephemeral loopback HTTP server and returns a ready-to-use
  /// [GoogleDriveProvider] wired to that loopback callback.
  static Future<GoogleDriveProvider> createGoogleDriveProvider({
    required String accountId,
    required String clientId,
    String? clientSecret,
    OAuthTokenStore? tokenStore,
  }) async {
    // Bind an ephemeral loopback server lazily ONLY when interactive OAuth
    // sign-in is actually required (zero idle sockets, zero TOCTOU port race).
    HttpServer? activeServer;

    final oauthClient = GoogleOAuthPkceClient(
      clientId: clientId,
      clientSecret: clientSecret,
      redirectUri: Uri.parse('http://127.0.0.1/oauth2redirect'),
      tokenStore: tokenStore ?? SecureOAuthTokenStore(accountId: accountId),
      prepareRedirectUri: () async {
        await activeServer?.close(force: true);
        activeServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        return Uri.parse(
          'http://127.0.0.1:${activeServer!.port}/oauth2redirect',
        );
      },
      authorizer: (authUrl, expectedRedirectUri) async {
        final server = activeServer ??
            await HttpServer.bind(
              InternetAddress.loopbackIPv4,
              expectedRedirectUri.port,
            );
        activeServer = null;
        try {
          final expectedState = authUrl.queryParameters['state'];
          final launched = await launchUrl(
            authUrl,
            mode: LaunchMode.externalApplication,
          );
          if (!launched) {
            throw const StorageAuthException(
              'Could not open the system browser for Google sign-in.',
            );
          }

          final codeCompleter = Completer<String>();
          final subscription = server.listen((request) async {
            if (request.uri.path != expectedRedirectUri.path) {
              request.response
                ..statusCode = HttpStatus.notFound
                ..write('Not found');
              await request.response.close();
              return;
            }

            final error = request.uri.queryParameters['error'];
            final returnedState = request.uri.queryParameters['state'];
            final code = request.uri.queryParameters['code'];

            if (error != null) {
              await _writeHtmlResponse(
                request.response,
                title: 'ZKVdrive — Authorization Cancelled',
                body:
                    'Google sign-in was cancelled ($error). You can close this tab.',
              );
              if (!codeCompleter.isCompleted) {
                codeCompleter.completeError(
                  StorageAuthException('Google OAuth error: $error'),
                );
              }
              return;
            }

            if (expectedState != null && returnedState != expectedState) {
              await _writeHtmlResponse(
                request.response,
                title: 'ZKVdrive — Security Check Failed',
                body: 'Invalid OAuth state parameter. Please try again.',
              );
              if (!codeCompleter.isCompleted) {
                codeCompleter.completeError(
                  const StorageAuthException('OAuth state mismatch.'),
                );
              }
              return;
            }

            if (code == null || code.isEmpty) {
              await _writeHtmlResponse(
                request.response,
                title: 'ZKVdrive — Missing Code',
                body: 'No authorization code received. Please try again.',
              );
              if (!codeCompleter.isCompleted) {
                codeCompleter.completeError(
                  const StorageAuthException('Missing OAuth authorization code.'),
                );
              }
              return;
            }

            await _writeHtmlResponse(
              request.response,
              title: 'ZKVdrive — Connected',
              body:
                  'Google Drive connected! You can close this tab and return to ZKVdrive.',
            );
            if (!codeCompleter.isCompleted) {
              codeCompleter.complete(code);
            }
          });

          try {
            return await codeCompleter.future.timeout(
              const Duration(minutes: 3),
              onTimeout: () => throw const StorageAuthException(
                'Google sign-in timed out after 3 minutes.',
              ),
            );
          } finally {
            await subscription.cancel();
          }
        } finally {
          await server.close(force: true);
        }
      },
    );

    return GoogleDriveProvider(oauthClient: oauthClient);
  }

  static Future<void> _writeHtmlResponse(
    HttpResponse response, {
    required String title,
    required String body,
  }) async {
    const escape = HtmlEscape(HtmlEscapeMode.element);
    final safeTitle = escape.convert(title);
    final safeBody = escape.convert(body);
    response
      ..statusCode = HttpStatus.ok
      ..headers.contentType = ContentType.html
      ..write('''
<!DOCTYPE html>
<html>
<head><meta charset="utf-8"><title>$safeTitle</title>
<style>body{font-family:-apple-system,BlinkMacSystemFont,sans-serif;display:flex;align-items:center;justify-content:center;min-height:100vh;margin:0;background:#0b1120;color:#f1f5f9;}
.card{max-width:420px;padding:32px;border-radius:16px;background:#111c33;border:1px solid #1e293b;text-align:center;}
h1{font-size:1.25rem;margin:0 0 12px;}p{color:#94a3b8;margin:0;line-height:1.5;}</style>
</head>
<body><div class="card"><h1>$safeTitle</h1><p>$safeBody</p></div></body>
</html>''');
    await response.close();
  }
}
