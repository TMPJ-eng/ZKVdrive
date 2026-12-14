import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

/// Result of a manual, user-initiated GitHub Releases update check.
class UpdateCheckResult {
  const UpdateCheckResult({
    required this.currentVersion,
    required this.latestVersion,
    required this.hasUpdate,
    required this.releaseUrl,
    this.downloadUrl,
  });

  final String currentVersion;
  final String latestVersion;
  final bool hasUpdate;
  final Uri releaseUrl;
  final Uri? downloadUrl;

  /// Preferred URL to open in the user's browser (OS-specific binary if matched,
  /// otherwise the GitHub Release page).
  Uri get targetUri => downloadUrl ?? releaseUrl;
}

/// Exception thrown when a manual update check fails (network or HTTP error).
class UpdateCheckException implements Exception {
  const UpdateCheckException(this.message, [this.cause]);

  final String message;
  final Object? cause;

  @override
  String toString() => 'UpdateCheckException: $message';
}

/// 100% manual, opt-in update checker querying GitHub Releases ONLY when
/// explicitly triggered by the user. Zero background or startup traffic.
class UpdateCheckerService {
  UpdateCheckerService({
    http.Client? httpClient,
    String? platformOverride,
  })  : _httpClient = httpClient ?? http.Client(),
        // ignore: prefer_initializing_formals
        _platformOverride = platformOverride;

  static final Uri latestReleaseApiUri = Uri.parse(
    'https://api.github.com/repos/TMPJ-eng/ZKVdrive/releases/latest',
  );
  static final Uri releasesPageUri = Uri.parse(
    'https://github.com/TMPJ-eng/ZKVdrive/releases',
  );

  final http.Client _httpClient;
  final String? _platformOverride;

  /// Compares two semantic version strings (e.g. `v0.1.2` vs `0.1.1+1`).
  ///
  /// Returns `< 0` if [a] < [b], `0` if equal, `> 0` if [a] > [b].
  static int compareSemver(String a, String b) {
    final pa = _parseSemver(a);
    final pb = _parseSemver(b);
    for (var i = 0; i < 3; i++) {
      if (pa[i] != pb[i]) return pa[i].compareTo(pb[i]);
    }
    return 0;
  }

  static List<int> _parseSemver(String raw) {
    var cleaned = raw.trim();
    if (cleaned.startsWith('v') || cleaned.startsWith('V')) {
      cleaned = cleaned.substring(1);
    }
    // Strip build metadata (+...) and prerelease (-...)
    cleaned = cleaned.split('+').first.split('-').first;
    final parts = cleaned.split('.');
    return List<int>.generate(
      3,
      (i) => i < parts.length ? (int.tryParse(parts[i]) ?? 0) : 0,
    );
  }

  /// Queries GitHub Releases latest endpoint on demand and compares against
  /// [currentVersion].
  Future<UpdateCheckResult> checkForUpdates({
    required String currentVersion,
  }) async {
    final http.Response response;
    try {
      response = await _httpClient.get(
        latestReleaseApiUri,
        headers: const {'Accept': 'application/vnd.github+json'},
      );
    } catch (e) {
      throw UpdateCheckException('Network error while checking for updates.', e);
    }

    if (response.statusCode == 404) {
      // No release published yet -> treat as up to date.
      return UpdateCheckResult(
        currentVersion: currentVersion,
        latestVersion: currentVersion,
        hasUpdate: false,
        releaseUrl: releasesPageUri,
      );
    }

    if (response.statusCode != 200) {
      throw UpdateCheckException(
        'GitHub Releases API returned HTTP ${response.statusCode}.',
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const UpdateCheckException('Malformed response from GitHub API.');
    }

    final tagName = decoded['tag_name'];
    if (tagName is! String || tagName.isEmpty) {
      throw const UpdateCheckException('Missing tag_name in GitHub Release.');
    }

    final htmlUrlRaw = decoded['html_url'] as String?;
    final releaseUrl =
        htmlUrlRaw != null ? Uri.parse(htmlUrlRaw) : releasesPageUri;

    final assets = (decoded['assets'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final downloadUrl = _matchAssetForCurrentOs(assets);

    final hasUpdate = compareSemver(tagName, currentVersion) > 0;
    return UpdateCheckResult(
      currentVersion: currentVersion,
      latestVersion: tagName,
      hasUpdate: hasUpdate,
      releaseUrl: releaseUrl,
      downloadUrl: downloadUrl,
    );
  }

  Uri? _matchAssetForCurrentOs(List<Map<String, dynamic>> assets) {
    final os = _platformOverride ?? _currentPlatformName();
    final patterns = switch (os) {
      'macos' => [RegExp(r'\.dmg$', caseSensitive: false), RegExp(r'macos.*\.zip$', caseSensitive: false)],
      'windows' => [RegExp(r'\.msix$', caseSensitive: false), RegExp(r'\.exe$', caseSensitive: false), RegExp(r'windows.*\.zip$', caseSensitive: false)],
      'linux' => [RegExp(r'\.AppImage$', caseSensitive: false), RegExp(r'\.deb$', caseSensitive: false), RegExp(r'linux.*\.tar\.gz$', caseSensitive: false)],
      'android' => [RegExp(r'\.apk$', caseSensitive: false)],
      'ios' => [RegExp(r'\.ipa$', caseSensitive: false)],
      _ => const <RegExp>[],
    };

    for (final pattern in patterns) {
      for (final asset in assets) {
        final name = asset['name'] as String? ?? '';
        final url = asset['browser_download_url'] as String?;
        if (url != null && pattern.hasMatch(name) && !name.endsWith('.sha256')) {
          return Uri.parse(url);
        }
      }
    }
    return null;
  }

  String _currentPlatformName() {
    if (Platform.isMacOS) return 'macos';
    if (Platform.isWindows) return 'windows';
    if (Platform.isLinux) return 'linux';
    if (Platform.isAndroid) return 'android';
    if (Platform.isIOS) return 'ios';
    return 'unknown';
  }
}
