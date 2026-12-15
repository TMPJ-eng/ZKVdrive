import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zkvdrive/app/update_checker_service.dart';
import 'package:zkvdrive/features/settings/about_security_screen.dart';
import 'package:zkvdrive/l10n/app_localizations.dart';

void main() {
  group('UpdateCheckerService.compareSemver', () {
    test('compares major, minor, patch and ignores v prefix or build metadata', () {
      expect(UpdateCheckerService.compareSemver('v0.1.1', '0.1.0'), greaterThan(0));
      expect(UpdateCheckerService.compareSemver('v0.1.1', '0.1.1+2'), equals(0));
      expect(UpdateCheckerService.compareSemver('v0.1.0', '0.2.0'), lessThan(0));
      expect(UpdateCheckerService.compareSemver('1.0.0', 'v0.9.9'), greaterThan(0));
    });

    test('resolveMacOsAppBundlePath extracts .app path from macOS executable', () {
      expect(
        UpdateCheckerService.resolveMacOsAppBundlePath(
          '/Applications/ZKVdrive.app/Contents/MacOS/ZKVdrive',
        ),
        equals('/Applications/ZKVdrive.app'),
      );
      expect(
        UpdateCheckerService.resolveMacOsAppBundlePath('/usr/local/bin/dart'),
        isNull,
      );
    });
  });

  group('UpdateCheckerService.checkForUpdates', () {
    test('detects newer release and selects OS-matching binary asset', () async {
      final mockHttp = MockClient((request) async {
        expect(
          request.url.toString(),
          equals('https://api.github.com/repos/TMPJ-eng/ZKVdrive/releases/latest'),
        );
        return http.Response(
          jsonEncode({
            'tag_name': 'v0.2.0',
            'html_url': 'https://github.com/TMPJ-eng/ZKVdrive/releases/tag/v0.2.0',
            'assets': [
              {
                'name': 'ZKVdrive-v0.2.0-macos.dmg',
                'browser_download_url':
                    'https://github.com/TMPJ-eng/ZKVdrive/releases/download/v0.2.0/ZKVdrive-v0.2.0-macos.dmg',
              },
              {
                'name': 'ZKVdrive-v0.2.0-android.apk',
                'browser_download_url':
                    'https://github.com/TMPJ-eng/ZKVdrive/releases/download/v0.2.0/ZKVdrive-v0.2.0-android.apk',
              },
            ],
          }),
          200,
        );
      });

      final service = UpdateCheckerService(
        httpClient: mockHttp,
        platformOverride: 'macos',
      );
      final result = await service.checkForUpdates(currentVersion: '0.1.1');

      expect(result.hasUpdate, isTrue);
      expect(result.latestVersion, equals('v0.2.0'));
      expect(
        result.targetUri.toString(),
        endsWith('ZKVdrive-v0.2.0-macos.dmg'),
      );
    });

    test('matches macos-sandboxed.dmg vs macos.dmg based on sandbox edition flag', () async {
      final mockHttp = MockClient((_) async {
        return http.Response(
          jsonEncode({
            'tag_name': 'v0.3.0',
            'html_url': 'https://github.com/TMPJ-eng/ZKVdrive/releases/tag/v0.3.0',
            'assets': [
              {
                'name': 'ZKVdrive-v0.3.0-macos-sandboxed.dmg',
                'browser_download_url':
                    'https://github.com/TMPJ-eng/ZKVdrive/releases/download/v0.3.0/ZKVdrive-v0.3.0-macos-sandboxed.dmg',
              },
              {
                'name': 'ZKVdrive-v0.3.0-macos.dmg',
                'browser_download_url':
                    'https://github.com/TMPJ-eng/ZKVdrive/releases/download/v0.3.0/ZKVdrive-v0.3.0-macos.dmg',
              },
            ],
          }),
          200,
        );
      });

      final standard = UpdateCheckerService(
        httpClient: mockHttp,
        platformOverride: 'macos',
        isMacOsSandboxedOverride: false,
      );
      final sandboxed = UpdateCheckerService(
        httpClient: mockHttp,
        platformOverride: 'macos',
        isMacOsSandboxedOverride: true,
      );

      final resStd = await standard.checkForUpdates(currentVersion: '0.1.20');
      final resSbx = await sandboxed.checkForUpdates(currentVersion: '0.1.20');

      expect(resStd.assetName, equals('ZKVdrive-v0.3.0-macos.dmg'));
      expect(resSbx.assetName, equals('ZKVdrive-v0.3.0-macos-sandboxed.dmg'));
    });

    test('reports up to date when local version matches latest release', () async {
      final mockHttp = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'tag_name': 'v0.1.1',
            'html_url': 'https://github.com/TMPJ-eng/ZKVdrive/releases/tag/v0.1.1',
            'assets': [],
          }),
          200,
        ),
      );

      final service = UpdateCheckerService(httpClient: mockHttp);
      final result = await service.checkForUpdates(currentVersion: '0.1.1');

      expect(result.hasUpdate, isFalse);
      expect(result.latestVersion, equals('v0.1.1'));
    });

    test('falls back to web /releases/latest redirect on HTTP 403 rate limit', () async {
      final mockHttp = MockClient.streaming((request, bodyStream) async {
        if (request.url.host == 'api.github.com') {
          return http.StreamedResponse(
            Stream.value(utf8.encode('API rate limit exceeded')),
            403,
          );
        }
        return http.StreamedResponse(
          const Stream.empty(),
          302,
          headers: {
            'location': 'https://github.com/TMPJ-eng/ZKVdrive/releases/tag/v0.2.9',
          },
        );
      });

      final service = UpdateCheckerService(
        httpClient: mockHttp,
        platformOverride: 'macos',
      );
      final result = await service.checkForUpdates(currentVersion: '0.1.9');

      expect(result.hasUpdate, isTrue);
      expect(result.latestVersion, equals('v0.2.9'));
      expect(result.assetName, equals('ZKVdrive-v0.2.9-macos.dmg'));
      expect(
        result.downloadUrl.toString(),
        endsWith('/releases/download/v0.2.9/ZKVdrive-v0.2.9-macos.dmg'),
      );
      expect(
        result.checksumsUrl.toString(),
        endsWith('/releases/download/v0.2.9/SHA256SUMS.txt'),
      );
    });

    test('throws UpdateCheckException on HTTP error', () async {
      final mockHttp = MockClient((_) async => http.Response('server error', 500));
      final service = UpdateCheckerService(httpClient: mockHttp);

      await expectLater(
        service.checkForUpdates(currentVersion: '0.1.1'),
        throwsA(isA<UpdateCheckException>()),
      );
    });
  });

  group('AboutSecurityScreen manual update checker UI', () {
    testWidgets('makes zero HTTP calls on mount and checks only when user taps button', (
      WidgetTester tester,
    ) async {
      var httpCallCount = 0;
      final mockHttp = MockClient((_) async {
        httpCallCount++;
        return http.Response(
          jsonEncode({
            'tag_name': 'v0.2.5',
            'html_url': 'https://github.com/TMPJ-eng/ZKVdrive/releases/tag/v0.2.5',
            'assets': [],
          }),
          200,
        );
      });

      final service = UpdateCheckerService(httpClient: mockHttp);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: AboutSecurityScreen(
            updateChecker: service,
            currentVersionOverride: '0.1.1',
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Zero unsolicited traffic on screen open
      expect(httpCallCount, equals(0));
      expect(find.text('Version 0.1.1'), findsOneWidget);

      // User manually clicks "Check for updates"
      await tester.tap(find.byKey(const Key('about_check_updates_button')));
      await tester.pumpAndSettle();

      expect(httpCallCount, equals(1));
      expect(find.byKey(const Key('about_update_available_text')), findsOneWidget);
      expect(find.byKey(const Key('about_download_update_button')), findsOneWidget);
    });

    testWidgets('downloads, SHA-256 verifies, and launches installer in one click', (
      WidgetTester tester,
    ) async {
      File? openedFile;
      final fakeFile = File('/tmp/ZKVdrive-v0.2.5-macos.dmg');
      final service = _FakeInAppUpdateChecker(downloadedFile: fakeFile);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: AboutSecurityScreen(
            updateChecker: service,
            currentVersionOverride: '0.1.6',
            openInstallerOverride: (file) async {
              openedFile = file;
              return true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('about_check_updates_button')));
      await tester.pumpAndSettle();

      expect(find.text('Download & install'), findsOneWidget);
      await tester.tap(find.byKey(const Key('about_download_update_button')));
      await tester.pumpAndSettle();

      expect(openedFile, isNotNull);
      expect(openedFile!.path, endsWith('ZKVdrive-v0.2.5-macos.dmg'));
      expect(find.byKey(const Key('about_update_installed_text')), findsOneWidget);
      expect(find.byKey(const Key('about_reopen_installer_button')), findsOneWidget);
    });
  });

  group('UpdateCheckerService SHA-256 verification & download', () {
    test('downloadAndVerifyUpdate saves binary, emits progress, and verifies SHA-256', () async {
      final tempDir = await Directory.systemTemp.createTemp('zkv_upd_ok_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });

      final binaryBytes = utf8.encode('valid-macos-dmg-binary-v0.2.5');
      final expectedHash = sha256.convert(binaryBytes).toString();
      final phases = <UpdateDownloadPhase>[];

      final mockHttp = MockClient.streaming((request, bodyStream) async {
        if (request.url.toString().endsWith('.dmg')) {
          return http.StreamedResponse(
            Stream.value(binaryBytes),
            200,
            contentLength: binaryBytes.length,
          );
        }
        return http.StreamedResponse(
          Stream.value(
            utf8.encode('$expectedHash  ZKVdrive-v0.2.5-macos.dmg\n'),
          ),
          200,
        );
      });

      final service = UpdateCheckerService(
        httpClient: mockHttp,
        platformOverride: 'macos',
      );
      final update = UpdateCheckResult(
        currentVersion: '0.1.6',
        latestVersion: 'v0.2.5',
        hasUpdate: true,
        releaseUrl: Uri.parse('https://github.com/TMPJ-eng/ZKVdrive/releases/tag/v0.2.5'),
        downloadUrl: Uri.parse('https://github.com/TMPJ-eng/ZKVdrive/releases/download/v0.2.5/ZKVdrive-v0.2.5-macos.dmg'),
        assetName: 'ZKVdrive-v0.2.5-macos.dmg',
        assetSize: binaryBytes.length,
        checksumsUrl: Uri.parse('https://github.com/TMPJ-eng/ZKVdrive/releases/download/v0.2.5/SHA256SUMS.txt'),
      );

      final result = await service.downloadAndVerifyUpdate(
        update: update,
        destinationDir: tempDir,
        onProgress: (p) => phases.add(p.phase),
      );

      expect(result.checksumVerified, isTrue);
      expect(result.sha256Hex, equals(expectedHash));
      expect(await result.file.exists(), isTrue);
      expect(await result.file.readAsBytes(), equals(binaryBytes));
      expect(
        phases,
        containsAllInOrder([
          UpdateDownloadPhase.downloading,
          UpdateDownloadPhase.verifying,
          UpdateDownloadPhase.ready,
        ]),
      );
    });
    test('parseSha256Sums parses standard and binary-mode lines', () {
      const hashA =
          '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
      const hashB =
          'FEDCBA9876543210FEDCBA9876543210FEDCBA9876543210FEDCBA9876543210';
      const content = '''
$hashA  ZKVdrive-v0.1.7-macos.dmg
$hashB *ZKVdrive-v0.1.7-linux-x64.tar.gz
''';

      expect(
        UpdateCheckerService.parseSha256Sums(
          content,
          'ZKVdrive-v0.1.7-macos.dmg',
        ),
        equals(hashA),
      );
      expect(
        UpdateCheckerService.parseSha256Sums(
          content,
          'ZKVdrive-v0.1.7-linux-x64.tar.gz',
        ),
        equals(hashB.toLowerCase()),
      );
      expect(
        UpdateCheckerService.parseSha256Sums(content, 'missing.dmg'),
        isNull,
      );
    });

    test('downloadAndVerifyUpdate deletes file and throws on SHA-256 mismatch', () async {
      final tempDir = await Directory.systemTemp.createTemp('zkv_upd_bad_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });

      final tamperedBytes = utf8.encode('tampered-binary-payload');
      const wrongHash =
          'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

      final mockHttp = MockClient.streaming((request, bodyStream) async {
        if (request.url.toString().endsWith('.dmg')) {
          return http.StreamedResponse(
            Stream.value(tamperedBytes),
            200,
            contentLength: tamperedBytes.length,
          );
        }
        return http.StreamedResponse(
          Stream.value(
            utf8.encode('$wrongHash  ZKVdrive-v0.2.0-macos.dmg\n'),
          ),
          200,
        );
      });

      final service = UpdateCheckerService(
        httpClient: mockHttp,
        platformOverride: 'macos',
      );
      final update = UpdateCheckResult(
        currentVersion: '0.1.6',
        latestVersion: 'v0.2.0',
        hasUpdate: true,
        releaseUrl: Uri.parse('https://github.com/TMPJ-eng/ZKVdrive/releases/tag/v0.2.0'),
        downloadUrl: Uri.parse('https://github.com/TMPJ-eng/ZKVdrive/releases/download/v0.2.0/ZKVdrive-v0.2.0-macos.dmg'),
        assetName: 'ZKVdrive-v0.2.0-macos.dmg',
        checksumsUrl: Uri.parse('https://github.com/TMPJ-eng/ZKVdrive/releases/download/v0.2.0/SHA256SUMS.txt'),
      );

      await expectLater(
        service.downloadAndVerifyUpdate(
          update: update,
          destinationDir: tempDir,
        ),
        throwsA(isA<UpdateCheckException>()),
      );

      // Ensure tampered file was deleted immediately
      final remaining = await tempDir.list().toList();
      expect(remaining, isEmpty);
    });

    test('downloadAndVerifyUpdate fails closed when SHA256SUMS.txt is missing', () async {
      final tempDir = await Directory.systemTemp.createTemp('zkv_upd_nosum_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });

      final mockHttp = MockClient.streaming((request, bodyStream) async {
        return http.StreamedResponse(
          Stream.value(utf8.encode('unverified-binary')),
          200,
        );
      });

      final service = UpdateCheckerService(
        httpClient: mockHttp,
        platformOverride: 'macos',
      );
      final update = UpdateCheckResult(
        currentVersion: '0.1.15',
        latestVersion: 'v0.2.0',
        hasUpdate: true,
        releaseUrl: Uri.parse('https://github.com/TMPJ-eng/ZKVdrive/releases/tag/v0.2.0'),
        downloadUrl: Uri.parse('https://github.com/TMPJ-eng/ZKVdrive/releases/download/v0.2.0/ZKVdrive-v0.2.0-macos.dmg'),
        assetName: 'ZKVdrive-v0.2.0-macos.dmg',
        checksumsUrl: null,
      );

      await expectLater(
        service.downloadAndVerifyUpdate(
          update: update,
          destinationDir: tempDir,
        ),
        throwsA(isA<UpdateCheckException>()),
      );

      final remaining = await tempDir.list().toList();
      expect(remaining, isEmpty);
    });
  });
}

class _FakeInAppUpdateChecker extends UpdateCheckerService {
  _FakeInAppUpdateChecker({required this.downloadedFile})
      : super(platformOverride: 'macos');

  final File downloadedFile;

  @override
  Future<UpdateCheckResult> checkForUpdates({
    required String currentVersion,
  }) async {
    return UpdateCheckResult(
      currentVersion: currentVersion,
      latestVersion: 'v0.2.5',
      hasUpdate: true,
      releaseUrl: Uri.parse(
        'https://github.com/TMPJ-eng/ZKVdrive/releases/tag/v0.2.5',
      ),
      downloadUrl: Uri.parse(
        'https://github.com/TMPJ-eng/ZKVdrive/releases/download/v0.2.5/ZKVdrive-v0.2.5-macos.dmg',
      ),
      assetName: 'ZKVdrive-v0.2.5-macos.dmg',
      checksumsUrl: Uri.parse(
        'https://github.com/TMPJ-eng/ZKVdrive/releases/download/v0.2.5/SHA256SUMS.txt',
      ),
    );
  }

  @override
  Future<DownloadedUpdateResult> downloadAndVerifyUpdate({
    required UpdateCheckResult update,
    Directory? destinationDir,
    void Function(UpdateDownloadProgress progress)? onProgress,
  }) async {
    onProgress?.call(
      const UpdateDownloadProgress(
        phase: UpdateDownloadPhase.downloading,
        receivedBytes: 50,
        totalBytes: 100,
      ),
    );
    onProgress?.call(
      const UpdateDownloadProgress(
        phase: UpdateDownloadPhase.verifying,
        receivedBytes: 100,
        totalBytes: 100,
      ),
    );
    onProgress?.call(
      const UpdateDownloadProgress(
        phase: UpdateDownloadPhase.ready,
        receivedBytes: 100,
        totalBytes: 100,
      ),
    );
    return DownloadedUpdateResult(
      file: downloadedFile,
      sha256Hex:
          '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
      checksumVerified: true,
    );
  }
}
