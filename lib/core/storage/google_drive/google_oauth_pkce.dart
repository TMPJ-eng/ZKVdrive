import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import '../storage_exceptions.dart';

/// OAuth 2.0 tokens held client-side (no backend server).
class OAuthTokens {
  const OAuthTokens({
    required this.accessToken,
    required this.expiresAt,
    this.refreshToken,
    this.scope,
  });

  final String accessToken;
  final String? refreshToken;
  final DateTime expiresAt;
  final String? scope;

  /// Returns true if the access token is expired or within a 60-second margin.
  bool get isExpired =>
      DateTime.now().toUtc().isAfter(expiresAt.subtract(const Duration(seconds: 60)));
}

/// Pluggable persistence interface for OAuth tokens (e.g. OS Keychain / Keystore).
abstract interface class OAuthTokenStore {
  Future<OAuthTokens?> read();
  Future<void> write(OAuthTokens tokens);
  Future<void> clear();
}

/// Simple in-memory [OAuthTokenStore] suitable for tests or ephemeral sessions.
class InMemoryOAuthTokenStore implements OAuthTokenStore {
  OAuthTokens? _tokens;

  @override
  Future<OAuthTokens?> read() async => _tokens;

  @override
  Future<void> write(OAuthTokens tokens) async {
    _tokens = tokens;
  }

  @override
  Future<void> clear() async {
    _tokens = null;
  }
}

/// Platform callback responsible for opening [authorizationUrl] in the system
/// browser / ASWebAuthenticationSession / Custom Tabs and returning the
/// authorization `code` extracted from [redirectUri] after verifying `state`.
typedef OAuthAuthorizer = Future<String> Function(
  Uri authorizationUrl,
  Uri redirectUri,
);

/// Client-side OAuth 2.0 + PKCE (RFC 7636) client for Google Drive.
///
/// Security guarantees:
/// - Zero backend server.
/// - Zero embedded `client_secret` (public PKCE client only).
/// - Requests EXCLUSIVELY the minimal scope `https://www.googleapis.com/auth/drive.file`.
class GoogleOAuthPkceClient {
  GoogleOAuthPkceClient({
    required this.clientId,
    required this.redirectUri,
    required this.authorizer,
    this.prepareRedirectUri,
    this.clientSecret,
    OAuthTokenStore? tokenStore,
    http.Client? httpClient,
  })  : _tokenStore = tokenStore ?? InMemoryOAuthTokenStore(),
        _httpClient = httpClient ?? http.Client();

  /// Minimal Google Drive scope: the app can ONLY access files/folders it
  /// created itself (`ZKVdrive_Vault/`).
  static const String driveFileScope =
      'https://www.googleapis.com/auth/drive.file';

  static final Uri _authEndpoint =
      Uri.parse('https://accounts.google.com/o/oauth2/v2/auth');
  static final Uri _tokenEndpoint =
      Uri.parse('https://oauth2.googleapis.com/token');
  static final Uri _revokeEndpoint =
      Uri.parse('https://oauth2.googleapis.com/revoke');

  final String clientId;
  /// Optional OAuth Client Secret (required by Google's token endpoint for
  /// "Desktop app" OAuth clients even when using PKCE; never embedded in code).
  final String? clientSecret;
  final Uri redirectUri;
  final OAuthAuthorizer authorizer;
  /// Optional hook invoked right before interactive sign-in to bind an
  /// ephemeral loopback port on demand (avoiding idle sockets and TOCTOU races).
  final Future<Uri> Function()? prepareRedirectUri;
  final OAuthTokenStore _tokenStore;
  final http.Client _httpClient;

  OAuthTokens? _cachedTokens;

  bool get isAuthenticated => _cachedTokens != null;

  /// Generates a cryptographically random RFC 7636 `code_verifier` (43 chars).
  static String generateCodeVerifier([Random? random]) {
    final rng = random ?? Random.secure();
    final bytes = List<int>.generate(32, (_) => rng.nextInt(256));
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  /// Computes the RFC 7636 `S256` `code_challenge = BASE64URL(SHA256(verifier))`.
  static String computeCodeChallenge(String codeVerifier) {
    final digest = sha256.convert(ascii.encode(codeVerifier));
    return base64UrlEncode(digest.bytes).replaceAll('=', '');
  }

  /// Builds the Google OAuth 2.0 authorization URL with PKCE `S256` and the
  /// exclusive `drive.file` scope.
  Uri buildAuthorizationUrl({
    required String codeChallenge,
    required String state,
    Uri? redirectUriOverride,
  }) {
    return _authEndpoint.replace(
      queryParameters: {
        'client_id': clientId,
        'redirect_uri': (redirectUriOverride ?? redirectUri).toString(),
        'response_type': 'code',
        'scope': driveFileScope,
        'code_challenge': codeChallenge,
        'code_challenge_method': 'S256',
        'access_type': 'offline',
        'prompt': 'consent',
        'state': state,
      },
    );
  }

  /// Runs the interactive OAuth 2.0 + PKCE flow (or restores valid stored tokens).
  Future<OAuthTokens> signIn() async {
    final existing = _cachedTokens ?? await _tokenStore.read();
    if (existing != null) {
      _cachedTokens = existing;
      if (!existing.isExpired) {
        return existing;
      }
      if (existing.refreshToken != null) {
        return _refreshTokens(existing.refreshToken!);
      }
    }

    final codeVerifier = generateCodeVerifier();
    final codeChallenge = computeCodeChallenge(codeVerifier);
    final state = generateCodeVerifier();

    final effectiveRedirectUri =
        prepareRedirectUri != null ? await prepareRedirectUri!() : redirectUri;

    final authUrl = buildAuthorizationUrl(
      codeChallenge: codeChallenge,
      state: state,
      redirectUriOverride: effectiveRedirectUri,
    );

    final String authCode;
    try {
      authCode = await authorizer(authUrl, effectiveRedirectUri);
    } catch (e) {
      throw StorageAuthException('OAuth authorization cancelled or failed.', e);
    }

    if (authCode.isEmpty) {
      throw const StorageAuthException('Empty OAuth authorization code.');
    }

    // Exchange authorization code + PKCE code_verifier.
    // Google's "Desktop app" OAuth clients also require client_secret on the
    // token endpoint (per Google's Installed App OAuth 2.0 specification).
    final tokenBody = <String, String>{
      'client_id': clientId,
      'redirect_uri': effectiveRedirectUri.toString(),
      'grant_type': 'authorization_code',
      'code': authCode,
      'code_verifier': codeVerifier,
    };
    final secret = clientSecret?.trim();
    if (secret != null && secret.isNotEmpty) {
      tokenBody['client_secret'] = secret;
    }

    final response = await _httpClient.post(
      _tokenEndpoint,
      headers: const {'Content-Type': 'application/x-www-form-urlencoded'},
      body: tokenBody,
    );

    if (response.statusCode != 200) {
      final detail = _extractOAuthErrorDetail(response.body);
      throw StorageAuthException(
        'OAuth token exchange failed with HTTP ${response.statusCode}'
        '${detail != null ? ' ($detail)' : ''}.',
      );
    }

    final tokens = _parseTokenResponse(response.body);
    _cachedTokens = tokens;
    await _tokenStore.write(tokens);
    return tokens;
  }

  /// Returns a valid bearer access token, automatically refreshing if expired.
  Future<String> getValidAccessToken() async {
    final current = _cachedTokens ?? await _tokenStore.read();
    if (current == null) {
      throw const StorageAuthException(
        'Not authenticated with Google Drive. Call connect() first.',
      );
    }

    if (!current.isExpired) {
      _cachedTokens = current;
      return current.accessToken;
    }

    final refreshToken = current.refreshToken;
    if (refreshToken == null || refreshToken.isEmpty) {
      throw const StorageAuthException(
        'Access token expired and no refresh token is available.',
      );
    }

    final refreshed = await _refreshTokens(refreshToken);
    return refreshed.accessToken;
  }

  /// Revokes tokens (best-effort) and clears local token storage.
  Future<void> signOut() async {
    final tokenToRevoke = _cachedTokens?.refreshToken ?? _cachedTokens?.accessToken;
    _cachedTokens = null;
    await _tokenStore.clear();

    if (tokenToRevoke != null && tokenToRevoke.isNotEmpty) {
      try {
        await _httpClient.post(
          _revokeEndpoint,
          headers: const {'Content-Type': 'application/x-www-form-urlencoded'},
          body: {'token': tokenToRevoke},
        );
      } catch (_) {
        // Best-effort revocation; local credentials are already cleared.
      }
    }
  }

  Future<OAuthTokens> _refreshTokens(String refreshToken) async {
    final refreshBody = <String, String>{
      'client_id': clientId,
      'grant_type': 'refresh_token',
      'refresh_token': refreshToken,
    };
    final secret = clientSecret?.trim();
    if (secret != null && secret.isNotEmpty) {
      refreshBody['client_secret'] = secret;
    }

    final response = await _httpClient.post(
      _tokenEndpoint,
      headers: const {'Content-Type': 'application/x-www-form-urlencoded'},
      body: refreshBody,
    );

    if (response.statusCode != 200) {
      _cachedTokens = null;
      await _tokenStore.clear();
      final detail = _extractOAuthErrorDetail(response.body);
      throw StorageAuthException(
        'OAuth token refresh failed with HTTP ${response.statusCode}'
        '${detail != null ? ' ($detail)' : ''}.',
      );
    }

    final refreshed = _parseTokenResponse(
      response.body,
      fallbackRefreshToken: refreshToken,
    );
    _cachedTokens = refreshed;
    await _tokenStore.write(refreshed);
    return refreshed;
  }

  static String? _extractOAuthErrorDetail(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final err = decoded['error'] as String?;
        final desc = decoded['error_description'] as String?;
        if (err != null && desc != null && desc.isNotEmpty) {
          return '$err: $desc';
        }
        if (err != null && err.isNotEmpty) return err;
        if (desc != null && desc.isNotEmpty) return desc;
      }
    } catch (_) {}
    return null;
  }

  OAuthTokens _parseTokenResponse(
    String body, {
    String? fallbackRefreshToken,
  }) {
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) {
      throw const StorageAuthException('Malformed OAuth token response.');
    }

    final accessToken = decoded['access_token'];
    final expiresIn = decoded['expires_in'];
    if (accessToken is! String || expiresIn is! int) {
      throw const StorageAuthException(
        'OAuth token response missing access_token or expires_in.',
      );
    }

    return OAuthTokens(
      accessToken: accessToken,
      refreshToken: (decoded['refresh_token'] as String?) ?? fallbackRefreshToken,
      expiresAt: DateTime.now().toUtc().add(Duration(seconds: expiresIn)),
      scope: decoded['scope'] as String?,
    );
  }
}
