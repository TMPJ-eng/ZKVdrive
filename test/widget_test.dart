import 'dart:convert';
import 'dart:ffi' as ffi;
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sodium/sodium_sumo.dart' as sodium_vm;
import 'package:sodium_libs/sodium_libs_sumo.dart';
import 'package:zkvdrive/app/account_profile.dart';
import 'package:zkvdrive/app/biometric_vault_service.dart';
import 'package:zkvdrive/app/locale_preferences.dart';
import 'package:zkvdrive/app/vault_app_controller.dart';
import 'package:zkvdrive/core/crypto/crypto.dart';
import 'package:zkvdrive/main.dart';

import 'core/storage/mock_cloud_storage_provider.dart';

ffi.DynamicLibrary _openTestLibsodium() {
  if (Platform.isMacOS) {
    for (final path in const [
      '/opt/homebrew/lib/libsodium.dylib',
      '/usr/local/lib/libsodium.dylib',
      'libsodium.dylib',
    ]) {
      if (File(path).existsSync() || !path.startsWith('/')) {
        return ffi.DynamicLibrary.open(path);
      }
    }
  } else if (Platform.isLinux) {
    for (final path in const ['libsodium.so.26', 'libsodium.so.23', 'libsodium.so']) {
      try {
        return ffi.DynamicLibrary.open(path);
      } on ArgumentError {
        continue;
      }
    }
  } else if (Platform.isWindows) {
    return ffi.DynamicLibrary.open('libsodium.dll');
  }
  throw UnsupportedError('Could not load libsodium for host test platform.');
}

class _NoOpBiometricAuth implements BiometricAuthenticator {
  @override
  Future<bool> isBiometricAvailable() async => false;

  @override
  Future<bool> authenticate(String localizedReason) async => false;
}

class _InMemoryKeyStore implements HardwareKeyStore {
  final _map = <String, String>{};
  @override
  Future<String?> read(String key) async => _map[key];
  @override
  Future<void> write(String key, String value) async => _map[key] = value;
  @override
  Future<void> delete(String key) async => _map.remove(key);
}

void main() {
  late SodiumSumo sodium;
  late VaultCryptoEngine crypto;

  setUpAll(() async {
    sodium = await sodium_vm.SodiumSumoInit.init(_openTestLibsodium);
    crypto = VaultCryptoEngine(sodium);
  });

  VaultAppController createTestController({
    InMemoryLocalePreferenceStore? localeStore,
    InMemoryAccountRegistryStore? accountStore,
  }) =>
      VaultAppController(
        sodium: sodium,
        crypto: crypto,
        autoLockDuration: null,
        localeStore: localeStore ?? InMemoryLocalePreferenceStore(),
        accountStore: accountStore ?? InMemoryAccountRegistryStore(),
        revisionStore: InMemoryVaultRevisionStore(),
        biometricService: BiometricVaultService(
          authenticator: _NoOpBiometricAuth(),
          keyStore: _InMemoryKeyStore(),
        ),
      );

  testWidgets('Full UI flow: Auth -> Create Vault + Mandatory Recovery -> Explorer -> Viewer -> Lock/Unlock', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final mockCloud = MockCloudStorageProvider();
    final controller = createTestController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      ZKVdriveApp(
        controller: controller,
        enableDesktopDrop: false,
        onConnectGoogleDrive: (_, ctrl) => ctrl.connectProvider(mockCloud),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Auth screen shows ZKVdrive, Updates/Info chip, Google Drive + Local Folder active, others Coming Soon
    expect(find.text('ZKVdrive'), findsOneWidget);
    expect(find.byKey(const Key('auth_updates_settings_button')), findsOneWidget);
    expect(find.text('Google Drive'), findsOneWidget);
    expect(find.text('Local Encrypted Folder'), findsOneWidget);
    expect(find.text('WebDAV / Nextcloud'), findsOneWidget);
    expect(find.text('Active'), findsNWidgets(3));
    expect(find.text('Coming Soon'), findsNWidgets(2));
    expect(find.byKey(const Key('onboarding_language_picker')), findsOneWidget);

    await tester.tap(find.text('Google Drive'));
    await tester.pumpAndSettle();

    expect(find.text('No vault detected on this Drive'), findsOneWidget);

    // 2. Enter strong master password & verify strength gauge
    await tester.enterText(
      find.byKey(const Key('create_master_password_field')),
      'MySuper#StrongPass2026!',
    );
    await tester.pump();
    expect(find.text('Strength: Excellent'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('confirm_master_password_field')),
      'MySuper#StrongPass2026!',
    );
    await tester.pump();

    await tester.tap(find.text('Fast'));
    await tester.pump();

    await tester.tap(find.byKey(const Key('create_vault_submit_button')));
    await tester.pumpAndSettle();

    // 3. Mandatory recovery key screen
    expect(find.text('Mandatory Recovery Key'), findsOneWidget);
    expect(find.byKey(const Key('recovery_key_text')), findsOneWidget);

    final continueBtnBefore = tester.widget<FilledButton>(
      find.byKey(const Key('continue_after_recovery_button')),
    );
    expect(continueBtnBefore.onPressed, isNull);

    await tester.tap(find.byKey(const Key('recovery_saved_checkbox')));
    await tester.pump();

    await tester.tap(find.byKey(const Key('continue_after_recovery_button')));
    await tester.pumpAndSettle();

    // 4. Desktop Explorer with sidebar
    expect(find.byKey(const Key('desktop_upload_button')), findsOneWidget);
    expect(find.text('My Vault'), findsAtLeastNWidgets(1));

    await tester.tap(find.byKey(const Key('desktop_new_folder_button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('new_folder_name_field')),
      'Taxes 2026',
    );
    await tester.tap(find.byKey(const Key('confirm_create_folder_button')));
    await tester.pumpAndSettle();
    expect(find.text('Taxes 2026'), findsOneWidget);

    // Upload an encrypted text file and preview in SecureViewerScreen
    final secretText = 'Client-side encrypted secret note';
    final secretBytes = Uint8List.fromList(utf8.encode(secretText));
    await controller.uploadFile(
      name: 'secret_note.txt',
      plaintextStream: Stream.value(secretBytes),
      plaintextSize: secretBytes.length,
      mimeType: 'text/plain',
    );
    await tester.pumpAndSettle();

    expect(find.text('secret_note.txt'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('explorer_search_field')),
      'secret_note',
    );
    await tester.pump();
    expect(find.text('secret_note.txt'), findsOneWidget);
    expect(find.text('Taxes 2026'), findsNothing);

    await tester.tap(find.text('secret_note.txt'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('viewer_text_content')), findsOneWidget);
    expect(find.text(secretText), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    // 5. Lock vault -> UnlockVaultScreen -> unlock with password
    await controller.lockVault();
    await tester.pumpAndSettle();
    expect(find.text('Encrypted vault locked'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('unlock_secret_field')),
      'wrong-password',
    );
    await tester.tap(find.byKey(const Key('unlock_submit_button')));
    await tester.pumpAndSettle();
    expect(find.text('Incorrect master password.'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('unlock_secret_field')),
      'MySuper#StrongPass2026!',
    );
    await tester.tap(find.byKey(const Key('unlock_submit_button')));
    await tester.pumpAndSettle();
    expect(find.text('secret_note.txt'), findsOneWidget);
  });

  testWidgets('Dynamic language switching in Settings switches to Arabic RTL and persists choice', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final mockCloud = MockCloudStorageProvider();
    final localeStore = InMemoryLocalePreferenceStore();
    final controller = createTestController(localeStore: localeStore);
    addTearDown(controller.dispose);

    await controller.connectProvider(mockCloud);
    await controller.createVault(
      'I18nPass#2026!',
      profile: Argon2Profile.interactive,
    );
    controller.confirmRecoveryKeySaved();

    await tester.pumpWidget(
      ZKVdriveApp(controller: controller, enableDesktopDrop: false),
    );
    await tester.pumpAndSettle();

    // Open Settings tab from desktop sidebar
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    // Default English is LTR
    expect(find.byKey(const Key('settings_language_dropdown')), findsOneWidget);
    expect(
      Directionality.of(
        tester.element(find.byKey(const Key('settings_language_dropdown'))),
      ),
      equals(TextDirection.ltr),
    );

    // Switch language to Arabic (ar) -> must flip to TextDirection.rtl!
    await tester.tap(find.byKey(const Key('settings_language_dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('العربية').last);
    await tester.pumpAndSettle();

    expect(controller.locale, equals(const Locale('ar')));
    expect(await localeStore.readLanguageCode(), equals('ar'));
    expect(find.text('الإعدادات'), findsAtLeastNWidgets(1));
    expect(
      Directionality.of(
        tester.element(find.byKey(const Key('settings_language_dropdown'))),
      ),
      equals(TextDirection.rtl),
    );

    // Switch to French (fr) -> must return to TextDirection.ltr
    await tester.tap(find.byKey(const Key('settings_language_dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Français').last);
    await tester.pumpAndSettle();

    expect(controller.locale, equals(const Locale('fr')));
    expect(await localeStore.readLanguageCode(), equals('fr'));
    expect(find.text('Paramètres'), findsAtLeastNWidgets(1));
    expect(
      Directionality.of(
        tester.element(find.byKey(const Key('settings_language_dropdown'))),
      ),
      equals(TextDirection.ltr),
    );
  });

  testWidgets('Adaptive layout switches to mobile NavigationBar on narrow screens and opens About & Security', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final mockCloud = MockCloudStorageProvider();
    final controller = createTestController();
    addTearDown(controller.dispose);

    await controller.connectProvider(mockCloud);
    await controller.createVault(
      'MobilePass#2026!',
      profile: Argon2Profile.interactive,
    );
    controller.confirmRecoveryKeySaved();

    await tester.pumpWidget(
      ZKVdriveApp(controller: controller, enableDesktopDrop: false),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsOneWidget);
    expect(find.byKey(const Key('desktop_upload_button')), findsNothing);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -1000));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('open_about_security_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open_about_security_button')));
    await tester.pumpAndSettle();

    expect(find.text('About & Security'), findsOneWidget);
    expect(find.text('100% Zero-Knowledge Architecture'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -1000));
    await tester.pumpAndSettle();
    expect(find.text('GNU GPLv3 Free Software License'), findsOneWidget);
    expect(find.byKey(const Key('about_github_url_text')), findsOneWidget);
  });

  testWidgets('Supports multiple Google Drive accounts + pre-login Updates & Info access', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final accountStore = InMemoryAccountRegistryStore();
    final controller = createTestController(accountStore: accountStore);
    addTearDown(controller.dispose);

    await controller.addGoogleDriveAccount(
      label: 'Google Drive Perso',
      clientId: 'client-1.apps.googleusercontent.com',
    );
    await controller.addGoogleDriveAccount(
      label: 'Google Drive Pro',
      clientId: 'client-1.apps.googleusercontent.com',
    );
    await controller.addLocalFolderAccount(
      label: 'SSD Backup Vault',
      folderPath: '/tmp/zkv_ssd',
    );

    await tester.pumpWidget(
      ZKVdriveApp(controller: controller, enableDesktopDrop: false),
    );
    await tester.pumpAndSettle();

    // All 3 accounts visible simultaneously on the home screen
    expect(find.text('Your vaults & accounts'), findsOneWidget);
    expect(find.text('Google Drive Perso'), findsOneWidget);
    expect(find.text('Google Drive Pro'), findsOneWidget);
    expect(find.text('SSD Backup Vault'), findsOneWidget);

    // User can open Updates & Info right from the start screen before signing in
    await tester.tap(find.byKey(const Key('auth_updates_settings_button')));
    await tester.pumpAndSettle();
    expect(find.text('About & Security'), findsOneWidget);
    expect(find.byKey(const Key('about_check_updates_button')), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    // Clicking Google Drive opens setup dialog -> opens interactive 5-step guide -> returns Client ID
    await tester.ensureVisible(find.text('Google Drive').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Google Drive').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('open_google_setup_guide_button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('open_google_setup_guide_button')));
    await tester.pumpAndSettle();
    expect(find.text('Google Drive Setup Guide'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -1500));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('google_guide_client_id_field')),
      'my-test-id.apps.googleusercontent.com',
    );
    await tester.enterText(
      find.byKey(const Key('google_guide_client_secret_field')),
      'GOCSPX-test-desktop-secret',
    );
    await tester.pump();
    await tester.ensureVisible(
      find.byKey(const Key('google_guide_save_button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('google_guide_save_button')));
    await tester.pumpAndSettle();

    expect(find.text('my-test-id.apps.googleusercontent.com'), findsOneWidget);
    expect(find.text('GOCSPX-test-desktop-secret'), findsOneWidget);
  });
}
