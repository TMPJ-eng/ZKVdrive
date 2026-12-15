import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

/// Phases of an in-app update download and verification.
enum UpdateDownloadPhase {
  downloading,
  verifying,
  ready,
}

/// Live progress snapshot emitted while downloading and verifying an update.
class UpdateDownloadProgress {
  const UpdateDownloadProgress({
    required this.phase,
    required this.receivedBytes,
    this.totalBytes,
  });

  final UpdateDownloadPhase phase;
  final int receivedBytes;
  final int? totalBytes;

  /// Fractional progress in `[0.0, 1.0]`, or `null` if total size is unknown.
  double? get fraction {
    final total = totalBytes;
    if (total == null || total <= 0) return null;
    return (receivedBytes / total).clamp(0.0, 1.0);
  }
}

/// Result of downloading and SHA-256-verifying a release asset locally.
class DownloadedUpdateResult {
  const DownloadedUpdateResult({
    required this.file,
    required this.sha256Hex,
    required this.checksumVerified,
  });

  final File file;
  final String sha256Hex;

  /// `true` when the downloaded file's SHA-256 matched `SHA256SUMS.txt` from
  /// the GitHub Release; `false` only if the release did not publish checksums.
  final bool checksumVerified;
}

/// Compile-time flag set to `true` when building the macOS App Sandbox variant
/// (`--dart-define=MACOS_SANDBOXED=true`).
const bool _kIsMacOsSandboxed = bool.fromEnvironment('MACOS_SANDBOXED');

/// A verified desktop update (macOS `.app`, Windows install dir, or Linux
/// bundle dir) extracted from the SHA-256-verified release archive and ready to
/// swap in place when the user clicks "Restart to update".
class StagedDesktopUpdate {
  const StagedDesktopUpdate({
    required this.platform,
    required this.targetPath,
    required this.stagedPath,
    required this.executablePath,
    required this.stagingRootDir,
  });

  /// `'macos'`, `'windows'`, or `'linux'`.
  final String platform;

  /// Target `.app` bundle (macOS) or application directory (Windows/Linux).
  final String targetPath;

  /// Staged `.app` bundle (macOS) or extracted directory (Windows/Linux).
  final String stagedPath;

  /// Executable or `.app` path to relaunch after replacement.
  final String executablePath;

  /// Temporary staging root directory deleted after the update completes.
  final Directory stagingRootDir;
}

/// Backward-compatible alias for macOS staged updates.
typedef StagedMacOsUpdate = StagedDesktopUpdate;

/// Result of a manual, user-initiated GitHub Releases update check.
class UpdateCheckResult {
  const UpdateCheckResult({
    required this.currentVersion,
    required this.latestVersion,
    required this.hasUpdate,
    required this.releaseUrl,
    this.downloadUrl,
    this.assetName,
    this.assetSize,
    this.checksumsUrl,
  });

  final String currentVersion;
  final String latestVersion;
  final bool hasUpdate;
  final Uri releaseUrl;
  final Uri? downloadUrl;
  final String? assetName;
  final int? assetSize;
  final Uri? checksumsUrl;

  /// Preferred URL to open in the user's browser (OS-specific binary if matched,
  /// otherwise the GitHub Release page).
  Uri get targetUri => downloadUrl ?? releaseUrl;
}

/// Exception thrown when a manual update check or download fails.
class UpdateCheckException implements Exception {
  const UpdateCheckException(this.message, [this.cause]);

  final String message;
  final Object? cause;

  @override
  String toString() => 'UpdateCheckException: $message';
}

/// 100% manual, opt-in update checker & verified installer querying GitHub
/// Releases ONLY when explicitly triggered by the user. Zero background or
/// startup traffic.
class UpdateCheckerService {
  UpdateCheckerService({
    http.Client? httpClient,
    String? platformOverride,
    bool? isMacOsSandboxedOverride,
  })  : _httpClient = httpClient ?? http.Client(),
        // ignore: prefer_initializing_formals
        _platformOverride = platformOverride,
        _isMacOsSandboxed = isMacOsSandboxedOverride ?? _kIsMacOsSandboxed;

  static final Uri latestReleaseApiUri = Uri.parse(
    'https://api.github.com/repos/TMPJ-eng/ZKVdrive/releases/latest',
  );
  static final Uri latestReleaseWebUri = Uri.parse(
    'https://github.com/TMPJ-eng/ZKVdrive/releases/latest',
  );
  static final Uri releasesPageUri = Uri.parse(
    'https://github.com/TMPJ-eng/ZKVdrive/releases',
  );

  static const Map<String, String> _githubHeaders = {
    'Accept': 'application/vnd.github+json',
    'User-Agent': 'ZKVdrive',
  };

  final http.Client _httpClient;
  final String? _platformOverride;
  final bool _isMacOsSandboxed;

  /// Current platform identifier (`macos`, `windows`, `linux`, `android`, `ios`).
  String get currentPlatform => _platformOverride ?? _currentPlatformName();

  /// Whether this macOS build is the strict App Sandbox variant.
  bool get isMacOsSandboxed => _isMacOsSandboxed;

  /// Whether this platform supports direct in-app download + SHA-256
  /// verification + launching the downloaded installer/archive.
  bool get supportsInAppDownload =>
      currentPlatform == 'macos' ||
      currentPlatform == 'linux' ||
      currentPlatform == 'windows';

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

  /// Parses a `SHA256SUMS.txt` file and returns the expected lowercase hex
  /// SHA-256 digest for [assetName], or `null` if not listed.
  static String? parseSha256Sums(String content, String assetName) {
    final target = assetName.trim();
    if (target.isEmpty) return null;

    final linePattern = RegExp(r'^([0-9a-fA-F]{64})\s+\*?(.+)$');
    for (final rawLine in const LineSplitter().convert(content)) {
      final line = rawLine.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      final match = linePattern.firstMatch(line);
      if (match == null) continue;
      final hash = match.group(1)!.toLowerCase();
      final name = match.group(2)!.trim();
      // Match exact filename or basename (in case of leading "./" or path)
      final basename = name.split('/').last.split(r'\').last;
      if (name == target || basename == target) {
        return hash;
      }
    }
    return null;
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
        headers: _githubHeaders,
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

    if (response.statusCode == 403 || response.statusCode == 429) {
      // Unauthenticated GitHub REST API rate limit (60 req/hr per IP) hit:
      // fall back to GitHub's web `/releases/latest` 302 redirect, which has
      // no API rate limit and exposes the exact latest tag name.
      return _checkViaWebRedirectFallback(currentVersion: currentVersion);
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
    final matched = _matchAssetForCurrentOs(assets);
    final checksumsUrl = _findChecksumsAsset(assets);

    final hasUpdate = compareSemver(tagName, currentVersion) > 0;
    return UpdateCheckResult(
      currentVersion: currentVersion,
      latestVersion: tagName,
      hasUpdate: hasUpdate,
      releaseUrl: releaseUrl,
      downloadUrl: matched?.url,
      assetName: matched?.name,
      assetSize: matched?.size,
      checksumsUrl: checksumsUrl,
    );
  }

  Future<UpdateCheckResult> _checkViaWebRedirectFallback({
    required String currentVersion,
  }) async {
    final http.StreamedResponse redirectResp;
    try {
      final req = http.Request('GET', latestReleaseWebUri)
        ..followRedirects = false
        ..headers['User-Agent'] = 'ZKVdrive';
      redirectResp = await _httpClient.send(req);
      // Drain stream so underlying socket can close cleanly.
      await redirectResp.stream.drain<void>();
    } catch (e) {
      throw UpdateCheckException(
        'GitHub API rate limit exceeded and redirect fallback failed.',
        e,
      );
    }

    final location = redirectResp.headers['location'] ?? '';
    final tagMatch = RegExp(r'/releases/tag/([^/?#]+)$').firstMatch(location);
    if (tagMatch == null) {
      throw UpdateCheckException(
        'GitHub Releases API rate limit exceeded (HTTP 403) and latest tag '
        'could not be resolved.',
      );
    }

    final tagName = Uri.decodeComponent(tagMatch.group(1)!);
    final releaseUrl = Uri.parse(
      'https://github.com/TMPJ-eng/ZKVdrive/releases/tag/$tagName',
    );
    final assetName = _conventionalAssetName(
      tagName,
      currentPlatform,
      macOsSandboxed: _isMacOsSandboxed,
    );
    final downloadUrl = assetName != null
        ? Uri.parse(
            'https://github.com/TMPJ-eng/ZKVdrive/releases/download/$tagName/$assetName',
          )
        : null;
    final checksumsUrl = Uri.parse(
      'https://github.com/TMPJ-eng/ZKVdrive/releases/download/$tagName/SHA256SUMS.txt',
    );

    return UpdateCheckResult(
      currentVersion: currentVersion,
      latestVersion: tagName,
      hasUpdate: compareSemver(tagName, currentVersion) > 0,
      releaseUrl: releaseUrl,
      downloadUrl: downloadUrl,
      assetName: assetName,
      checksumsUrl: checksumsUrl,
    );
  }

  static String? _conventionalAssetName(
    String tagName,
    String os, {
    bool macOsSandboxed = false,
  }) {
    return switch (os) {
      'macos' => macOsSandboxed
          ? 'ZKVdrive-$tagName-macos-sandboxed.dmg'
          : 'ZKVdrive-$tagName-macos.dmg',
      'linux' => 'ZKVdrive-$tagName-linux-x64.tar.gz',
      'windows' => 'ZKVdrive-$tagName-windows-x64.zip',
      'android' => 'ZKVdrive-$tagName-android.apk',
      'ios' => 'ZKVdrive-$tagName-ios-unsigned.ipa',
      _ => null,
    };
  }

  /// Streams the matched release binary to disk, computes its SHA-256 in a
  /// single pass, and verifies it against `SHA256SUMS.txt` when published.
  ///
  /// If verification fails, the downloaded file is immediately deleted and an
  /// Validates that an update asset or checksum URL uses HTTPS on an official
  /// GitHub download host so a tampered response cannot redirect downloads to
  /// an untrusted origin.
  static bool isAllowedGitHubDownloadUrl(Uri uri) {
    if (uri.scheme.toLowerCase() != 'https') return false;
    final host = uri.host.toLowerCase();
    return host == 'github.com' ||
        host == 'api.github.com' ||
        host == 'objects.githubusercontent.com' ||
        host == 'release-assets.githubusercontent.com' ||
        host.endsWith('.githubusercontent.com');
  }

  /// Escapes a string for safe embedding inside a PowerShell single-quoted
  /// literal (`'...'`), where no variable (`$`) or backtick expansion occurs.
  static String escapePowerShellSingleQuoted(String value) =>
      value.replaceAll("'", "''");

  /// Downloads [update.downloadUrl] to [destinationDir] (or a temporary folder),
  /// computes its SHA-256 in streaming, and verifies it against `SHA256SUMS.txt`
  /// when published by the release. If the checksum does not match, the
  /// downloaded file is immediately deleted and an [UpdateCheckException] is
  /// thrown.
  Future<DownloadedUpdateResult> downloadAndVerifyUpdate({
    required UpdateCheckResult update,
    Directory? destinationDir,
    void Function(UpdateDownloadProgress progress)? onProgress,
  }) async {
    final downloadUrl = update.downloadUrl;
    if (downloadUrl == null) {
      throw const UpdateCheckException(
        'No downloadable binary asset is available for this platform.',
      );
    }
    if (!isAllowedGitHubDownloadUrl(downloadUrl)) {
      throw UpdateCheckException(
        'Refusing to download update from untrusted URL: $downloadUrl',
      );
    }

    final dir = destinationDir ??
        await Directory.systemTemp.createTemp('zkvdrive_update_');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }

    final safeName = _sanitizeFileName(
      update.assetName ??
          (downloadUrl.pathSegments.isNotEmpty
              ? downloadUrl.pathSegments.last
              : 'zkvdrive-update'),
    );
    final partFile = File('${dir.path}${Platform.pathSeparator}$safeName.part');
    final finalFile = File('${dir.path}${Platform.pathSeparator}$safeName');

    final http.StreamedResponse streamed;
    try {
      final request = http.Request('GET', downloadUrl)
        ..headers['User-Agent'] = 'ZKVdrive';
      streamed = await _httpClient.send(request);
    } catch (e) {
      throw UpdateCheckException('Network error while downloading update.', e);
    }

    if (streamed.statusCode != 200) {
      throw UpdateCheckException(
        'Failed to download update (HTTP ${streamed.statusCode}).',
      );
    }

    final totalBytes = streamed.contentLength ?? update.assetSize;
    var receivedBytes = 0;

    final digestSink = _SingleDigestSink();
    final hashInput = sha256.startChunkedConversion(digestSink);
    final fileSink = partFile.openWrite();

    try {
      await for (final chunk in streamed.stream) {
        fileSink.add(chunk);
        hashInput.add(chunk);
        receivedBytes += chunk.length;
        onProgress?.call(
          UpdateDownloadProgress(
            phase: UpdateDownloadPhase.downloading,
            receivedBytes: receivedBytes,
            totalBytes: totalBytes,
          ),
        );
      }
      await fileSink.flush();
      await fileSink.close();
      hashInput.close();
    } catch (e) {
      try {
        await fileSink.close();
      } catch (_) {}
      if (await partFile.exists()) {
        await partFile.delete();
      }
      throw UpdateCheckException('Error writing downloaded update file.', e);
    }

    final actualSha256 = digestSink.digest.toString().toLowerCase();

    // Fail-closed integrity check: SHA256SUMS.txt MUST be published and match
    // the downloaded binary. Never accept an unverified update binary.
    final checksumsUrl = update.checksumsUrl;
    if (checksumsUrl == null) {
      if (await partFile.exists()) await partFile.delete();
      throw const UpdateCheckException(
        'Release does not provide SHA256SUMS.txt; refusing unverified binary.',
      );
    }
    if (!isAllowedGitHubDownloadUrl(checksumsUrl)) {
      if (await partFile.exists()) await partFile.delete();
      throw UpdateCheckException(
        'Refusing to fetch SHA256SUMS.txt from untrusted URL: $checksumsUrl',
      );
    }

    onProgress?.call(
      UpdateDownloadProgress(
        phase: UpdateDownloadPhase.verifying,
        receivedBytes: receivedBytes,
        totalBytes: totalBytes,
      ),
    );

    final http.Response sumsResponse;
    try {
      sumsResponse = await _httpClient.get(
        checksumsUrl,
        headers: const {'User-Agent': 'ZKVdrive'},
      );
    } catch (e) {
      if (await partFile.exists()) await partFile.delete();
      throw UpdateCheckException(
        'Network error while fetching SHA256SUMS.txt.',
        e,
      );
    }

    if (sumsResponse.statusCode != 200) {
      if (await partFile.exists()) await partFile.delete();
      throw UpdateCheckException(
        'Could not download SHA256SUMS.txt (HTTP ${sumsResponse.statusCode}).',
      );
    }

    final expected = parseSha256Sums(sumsResponse.body, safeName);
    if (expected == null) {
      if (await partFile.exists()) await partFile.delete();
      throw UpdateCheckException(
        'SHA-256 entry for $safeName was not found in SHA256SUMS.txt.',
      );
    }

    if (actualSha256 != expected) {
      if (await partFile.exists()) await partFile.delete();
      throw UpdateCheckException(
        'SHA-256 checksum mismatch for $safeName! '
        'Expected $expected but got $actualSha256.',
      );
    }
    const checksumVerified = true;

    if (await finalFile.exists()) {
      await finalFile.delete();
    }
    final savedFile = await partFile.rename(finalFile.path);

    onProgress?.call(
      UpdateDownloadProgress(
        phase: UpdateDownloadPhase.ready,
        receivedBytes: receivedBytes,
        totalBytes: totalBytes,
      ),
    );

    return DownloadedUpdateResult(
      file: savedFile,
      sha256Hex: actualSha256,
      checksumVerified: checksumVerified,
    );
  }

  /// Resolves the running macOS `.app` bundle path from [executablePath]
  /// (defaults to `Platform.resolvedExecutable`), e.g.
  /// `/Applications/ZKVdrive.app/Contents/MacOS/ZKVdrive` ->
  /// `/Applications/ZKVdrive.app`.
  static String? resolveMacOsAppBundlePath([String? executablePath]) {
    final exe = executablePath ?? Platform.resolvedExecutable;
    final match = RegExp(r'^(.*\.app)/Contents/MacOS/[^/]+$').firstMatch(exe);
    return match?.group(1);
  }

  /// Stages a SHA-256-verified desktop release archive (`.dmg` on macOS,
  /// `.zip` on Windows, `.tar.gz` on Linux) so the user can apply the update
  /// and relaunch ZKVdrive in one click.
  ///
  /// Returns `null` if in-place replacement is not permitted (for example in
  /// the strict macOS App Sandbox variant or read-only volume), allowing the UI
  /// to fall back seamlessly to opening the downloaded archive.
  Future<StagedDesktopUpdate?> stageDesktopUpdate(File archiveFile) async {
    if (Platform.isMacOS) {
      return stageMacOsDmgUpdate(archiveFile);
    }
    if (Platform.isWindows) {
      return _stageWindowsZipUpdate(archiveFile);
    }
    if (Platform.isLinux) {
      return _stageLinuxTarGzUpdate(archiveFile);
    }
    return null;
  }

  /// Mounts a verified macOS `.dmg` silently, copies the `.app` bundle into a
  /// temporary staging folder via `ditto`, and unmounts the `.dmg`.
  Future<StagedDesktopUpdate?> stageMacOsDmgUpdate(File dmgFile) async {
    if (!Platform.isMacOS ||
        _isMacOsSandboxed ||
        !dmgFile.path.toLowerCase().endsWith('.dmg')) {
      return null;
    }

    final targetAppPath = resolveMacOsAppBundlePath();
    if (targetAppPath == null) return null;

    if (!await _isDirectoryWritable(Directory(targetAppPath).parent)) {
      return null;
    }

    final stagingRoot =
        await Directory.systemTemp.createTemp('zkvdrive_stage_');
    final mountDir = Directory('${stagingRoot.path}/mnt');
    await mountDir.create(recursive: true);

    var mounted = false;
    try {
      final attach = await Process.run('hdiutil', [
        'attach',
        '-nobrowse',
        '-readonly',
        '-mountpoint',
        mountDir.path,
        dmgFile.path,
      ]);
      if (attach.exitCode != 0) return null;
      mounted = true;

      Directory? mountedApp;
      await for (final entity in mountDir.list(followLinks: false)) {
        if (entity is Directory && entity.path.endsWith('.app')) {
          mountedApp = entity;
          break;
        }
      }
      if (mountedApp == null) return null;

      final appName = mountedApp.path.split('/').last;
      final stagedAppPath = '${stagingRoot.path}/$appName';
      final copy = await Process.run('ditto', [mountedApp.path, stagedAppPath]);
      if (copy.exitCode != 0) return null;

      return StagedDesktopUpdate(
        platform: 'macos',
        targetPath: targetAppPath,
        stagedPath: stagedAppPath,
        executablePath: targetAppPath,
        stagingRootDir: stagingRoot,
      );
    } catch (_) {
      try {
        await stagingRoot.delete(recursive: true);
      } catch (_) {}
      return null;
    } finally {
      if (mounted) {
        try {
          await Process.run('hdiutil', [
            'detach',
            '-quiet',
            '-force',
            mountDir.path,
          ]);
        } catch (_) {}
      }
    }
  }

  Future<StagedDesktopUpdate?> _stageWindowsZipUpdate(File zipFile) async {
    if (!Platform.isWindows || !zipFile.path.toLowerCase().endsWith('.zip')) {
      return null;
    }
    final exeFile = File(Platform.resolvedExecutable);
    final targetDir = exeFile.parent;
    if (!await _isDirectoryWritable(targetDir)) return null;

    final stagingRoot =
        await Directory.systemTemp.createTemp('zkvdrive_stage_');
    final extractDir = Directory('${stagingRoot.path}\\extracted');
    await extractDir.create(recursive: true);

    try {
      final safeZip = escapePowerShellSingleQuoted(zipFile.path);
      final safeDest = escapePowerShellSingleQuoted(extractDir.path);
      final extract = await Process.run('powershell', [
        '-NoProfile',
        '-NonInteractive',
        '-Command',
        "Expand-Archive -LiteralPath '$safeZip' -DestinationPath '$safeDest' -Force",
      ]);
      if (extract.exitCode != 0) {
        await stagingRoot.delete(recursive: true);
        return null;
      }

      return StagedDesktopUpdate(
        platform: 'windows',
        targetPath: targetDir.path,
        stagedPath: extractDir.path,
        executablePath: exeFile.path,
        stagingRootDir: stagingRoot,
      );
    } catch (_) {
      try {
        await stagingRoot.delete(recursive: true);
      } catch (_) {}
      return null;
    }
  }

  Future<StagedDesktopUpdate?> _stageLinuxTarGzUpdate(File tarFile) async {
    if (!Platform.isLinux || !tarFile.path.toLowerCase().endsWith('.tar.gz')) {
      return null;
    }
    final exeFile = File(Platform.resolvedExecutable);
    final targetDir = exeFile.parent;
    if (!await _isDirectoryWritable(targetDir)) return null;

    final stagingRoot =
        await Directory.systemTemp.createTemp('zkvdrive_stage_');
    final extractDir = Directory('${stagingRoot.path}/extracted');
    await extractDir.create(recursive: true);

    try {
      final extract = await Process.run('tar', [
        '-xzf',
        tarFile.path,
        '-C',
        extractDir.path,
      ]);
      if (extract.exitCode != 0) {
        await stagingRoot.delete(recursive: true);
        return null;
      }

      return StagedDesktopUpdate(
        platform: 'linux',
        targetPath: targetDir.path,
        stagedPath: extractDir.path,
        executablePath: exeFile.path,
        stagingRootDir: stagingRoot,
      );
    } catch (_) {
      try {
        await stagingRoot.delete(recursive: true);
      } catch (_) {}
      return null;
    }
  }

  Future<bool> _isDirectoryWritable(Directory dir) async {
    try {
      final probe = File(
        '${dir.path}${Platform.pathSeparator}.zkvdrive_write_probe_${DateTime.now().microsecondsSinceEpoch}',
      );
      await probe.writeAsString('ok');
      await probe.delete();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Spawns a detached OS helper that waits for ZKVdrive to exit, replaces the
  /// installed application with [staged], and relaunches ZKVdrive automatically.
  Future<void> applyStagedDesktopUpdateAndRestart(
    StagedDesktopUpdate staged,
  ) async {
    if (staged.platform == 'macos') {
      // Atomic rollback-safe swap: stage into "$1.new", back up "$1" to
      // "$1.bak", move "$1.new" into place, and restore "$1.bak" on error.
      await Process.start(
        '/bin/sh',
        [
          '-c',
          'sleep 1; '
              'target="\$1"; staged="\$2"; root="\$3"; '
              'new_app="\${target}.new"; bak_app="\${target}.bak"; '
              'rm -rf "\$new_app" "\$bak_app"; '
              'if ditto "\$staged" "\$new_app"; then '
              '  if mv "\$target" "\$bak_app" && mv "\$new_app" "\$target"; then '
              '    rm -rf "\$bak_app" "\$root"; '
              '  else '
              '    [ -d "\$bak_app" ] && [ ! -d "\$target" ] && mv "\$bak_app" "\$target"; '
              '    rm -rf "\$new_app" "\$root"; '
              '  fi; '
              'else '
              '  rm -rf "\$new_app" "\$root"; '
              'fi; '
              'open -n "\$target"',
          '--',
          staged.targetPath,
          staged.stagedPath,
          staged.stagingRootDir.path,
        ],
        mode: ProcessStartMode.detached,
      );
      exit(0);
    }

    if (staged.platform == 'windows') {
      // Parameterized PowerShell script with arguments passed via argv —
      // eliminates cmd.exe / batch metacharacter injection (%, &, ^, ", $).
      final script = File('${staged.stagingRootDir.path}\\apply_update.ps1');
      await script.writeAsString(
        'param(\r\n'
        '  [Parameter(Mandatory=\$true)][string]\$StagedPath,\r\n'
        '  [Parameter(Mandatory=\$true)][string]\$TargetPath,\r\n'
        '  [Parameter(Mandatory=\$true)][string]\$ExecutablePath,\r\n'
        '  [Parameter(Mandatory=\$true)][string]\$StagingRoot\r\n'
        ')\r\n'
        'Start-Sleep -Seconds 2\r\n'
        'Get-ChildItem -LiteralPath \$StagedPath -Force | Copy-Item -Destination \$TargetPath -Recurse -Force\r\n'
        'Start-Process -FilePath \$ExecutablePath\r\n'
        'Remove-Item -LiteralPath \$StagingRoot -Recurse -Force -ErrorAction SilentlyContinue\r\n',
      );
      await Process.start(
        'powershell',
        [
          '-NoProfile',
          '-NonInteractive',
          '-ExecutionPolicy',
          'Bypass',
          '-File',
          script.path,
          '-StagedPath',
          staged.stagedPath,
          '-TargetPath',
          staged.targetPath,
          '-ExecutablePath',
          staged.executablePath,
          '-StagingRoot',
          staged.stagingRootDir.path,
        ],
        mode: ProcessStartMode.detached,
      );
      exit(0);
    }

    if (staged.platform == 'linux') {
      await Process.start(
        '/bin/sh',
        [
          '-c',
          'sleep 1; '
              'cp -rf "\$1"/. "\$2"/ && '
              'rm -rf "\$3"; '
              '"\$4" >/dev/null 2>&1 &',
          '--',
          staged.stagedPath,
          staged.targetPath,
          staged.stagingRootDir.path,
          staged.executablePath,
        ],
        mode: ProcessStartMode.detached,
      );
      exit(0);
    }
  }

  /// Backward-compatible alias.
  Future<void> applyStagedMacOsUpdateAndRestart(
    StagedDesktopUpdate staged,
  ) =>
      applyStagedDesktopUpdateAndRestart(staged);

  _MatchedAsset? _matchAssetForCurrentOs(List<Map<String, dynamic>> assets) {
    final os = currentPlatform;
    if (os == 'macos') {
      final preferred = _isMacOsSandboxed
          ? RegExp(r'macos-sandboxed\.dmg$', caseSensitive: false)
          : RegExp(r'macos\.dmg$', caseSensitive: false);
      for (final asset in assets) {
        final name = asset['name'] as String? ?? '';
        final url = asset['browser_download_url'] as String?;
        final size = asset['size'] is int ? asset['size'] as int : null;
        if (url != null && preferred.hasMatch(name) && !name.endsWith('.sha256')) {
          final parsed = Uri.tryParse(url);
          if (parsed != null && isAllowedGitHubDownloadUrl(parsed)) {
            return _MatchedAsset(name: name, url: parsed, size: size);
          }
        }
      }
    }

    final patterns = switch (os) {
      'macos' => [
          RegExp(r'\.dmg$', caseSensitive: false),
          RegExp(r'macos.*\.zip$', caseSensitive: false),
        ],
      'windows' => [
          RegExp(r'\.msix$', caseSensitive: false),
          RegExp(r'\.exe$', caseSensitive: false),
          RegExp(r'windows.*\.zip$', caseSensitive: false),
        ],
      'linux' => [
          RegExp(r'\.AppImage$', caseSensitive: false),
          RegExp(r'\.deb$', caseSensitive: false),
          RegExp(r'linux.*\.tar\.gz$', caseSensitive: false),
        ],
      'android' => [RegExp(r'\.apk$', caseSensitive: false)],
      'ios' => [RegExp(r'\.ipa$', caseSensitive: false)],
      _ => const <RegExp>[],
    };

    for (final pattern in patterns) {
      for (final asset in assets) {
        final name = asset['name'] as String? ?? '';
        final url = asset['browser_download_url'] as String?;
        final size = asset['size'] is int ? asset['size'] as int : null;
        if (url != null && pattern.hasMatch(name) && !name.endsWith('.sha256')) {
          final parsed = Uri.tryParse(url);
          if (parsed != null && isAllowedGitHubDownloadUrl(parsed)) {
            return _MatchedAsset(
              name: name,
              url: parsed,
              size: size,
            );
          }
        }
      }
    }
    return null;
  }

  Uri? _findChecksumsAsset(List<Map<String, dynamic>> assets) {
    for (final asset in assets) {
      final name = (asset['name'] as String? ?? '').trim();
      final url = asset['browser_download_url'] as String?;
      if (url != null && name.toUpperCase() == 'SHA256SUMS.TXT') {
        final parsed = Uri.tryParse(url);
        if (parsed != null && isAllowedGitHubDownloadUrl(parsed)) {
          return parsed;
        }
      }
    }
    return null;
  }

  static String _sanitizeFileName(String name) {
    final base = name.split('/').last.split(r'\').last.trim();
    if (base.isEmpty || base == '.' || base == '..') {
      return 'zkvdrive-update';
    }
    return base.replaceAll(RegExp(r'[^\w.\-]'), '_');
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

class _MatchedAsset {
  const _MatchedAsset({
    required this.name,
    required this.url,
    required this.size,
  });

  final String name;
  final Uri url;
  final int? size;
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
