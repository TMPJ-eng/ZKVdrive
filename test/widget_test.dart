import 'dart:convert';
import 'dart:ffi' as ffi;
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium_sumo.dart' as sodium_vm;
import 'package:sodium_libs/sodium_libs_sumo.dart';
import 'package:zkvdrive/app/biometric_vault_service.dart';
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

  testWidgets('Full UI flow: Auth -> Create Vault + Mandatory Recovery -> Explorer -> Viewer -> Lock/Unlock', (
    WidgetTester tester,
  ) async {
    // Desktop viewport (sidebar layout)
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final mockCloud = MockCloudStorageProvider();
    final controller = VaultAppController(
      sodium: sodium,
      crypto: crypto,
      autoLockDuration: null,
      biometricService: BiometricVaultService(
        authenticator: _NoOpBiometricAuth(),
        keyStore: _InMemoryKeyStore(),
      ),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      ZKVdriveApp(
        controller: controller,
        enableDesktopDrop: false,
        onConnectGoogleDrive: (_, ctrl) => ctrl.connectProvider(mockCloud),
      ),
    );

    // 1. Auth screen shows ZKVdrive, Google Drive active, others "Bientôt"
    expect(find.text('ZKVdrive'), findsOneWidget);
    expect(find.text('Google Drive'), findsOneWidget);
    expect(find.text('Actif'), findsOneWidget);
    expect(find.text('Bientôt'), findsNWidgets(3));

    // Tap Google Drive -> connects and detects no vault.json -> CreateVaultScreen
    await tester.tap(find.text('Google Drive'));
    await tester.pumpAndSettle();

    expect(find.text('Aucun coffre détecté sur ce Drive'), findsOneWidget);

    // 2. Enter strong master password & verify strength gauge
    await tester.enterText(
      find.byKey(const Key('create_master_password_field')),
      'MySuper#StrongPass2026!',
    );
    await tester.pump();
    expect(find.text('Robustesse : Excellent'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('confirm_master_password_field')),
      'MySuper#StrongPass2026!',
    );
    await tester.pump();

    // Select interactive profile for fast test execution
    await tester.tap(find.text('Rapide'));
    await tester.pump();

    await tester.tap(find.byKey(const Key('create_vault_submit_button')));
    await tester.pumpAndSettle();

    // 3. Mandatory recovery key screen
    expect(find.text('Clé de récupération obligatoire'), findsOneWidget);
    expect(find.byKey(const Key('recovery_key_text')), findsOneWidget);

    // Continue button must be disabled before checking the confirmation box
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
    expect(find.text('Mon Coffre'), findsAtLeastNWidgets(1));

    // Create a folder via UI dialog
    await tester.tap(find.byKey(const Key('desktop_new_folder_button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('new_folder_name_field')),
      'Impôts 2026',
    );
    await tester.tap(find.byKey(const Key('confirm_create_folder_button')));
    await tester.pumpAndSettle();
    expect(find.text('Impôts 2026'), findsOneWidget);

    // Upload an encrypted text file via controller and verify it appears & opens in SecureViewerScreen
    final secretText = 'Note secrète chiffrée côté client';
    final secretBytes = Uint8List.fromList(utf8.encode(secretText));
    await controller.uploadFile(
      name: 'note_secrete.txt',
      plaintextStream: Stream.value(secretBytes),
      plaintextSize: secretBytes.length,
      mimeType: 'text/plain',
    );
    await tester.pumpAndSettle();

    expect(find.text('note_secrete.txt'), findsOneWidget);

    // Local search filters decrypted index
    await tester.enterText(
      find.byKey(const Key('explorer_search_field')),
      'note_secrete',
    );
    await tester.pump();
    expect(find.text('note_secrete.txt'), findsOneWidget);
    expect(find.text('Impôts 2026'), findsNothing);

    // Tap file -> opens integrated SecureViewerScreen & decrypts in memory
    await tester.tap(find.text('note_secrete.txt'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('viewer_text_content')), findsOneWidget);
    expect(find.text(secretText), findsOneWidget);

    // Close viewer
    await tester.pageBack();
    await tester.pumpAndSettle();

    // 5. Lock vault -> UnlockVaultScreen -> unlock with password
    await controller.lockVault();
    await tester.pumpAndSettle();
    expect(find.text('Coffre chiffré verrouillé'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('unlock_secret_field')),
      'wrong-password',
    );
    await tester.tap(find.byKey(const Key('unlock_submit_button')));
    await tester.pumpAndSettle();
    expect(find.text('Mot de passe maître incorrect.'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('unlock_secret_field')),
      'MySuper#StrongPass2026!',
    );
    await tester.tap(find.byKey(const Key('unlock_submit_button')));
    await tester.pumpAndSettle();
    expect(find.text('note_secrete.txt'), findsOneWidget);
  });

  testWidgets('Adaptive layout switches to mobile NavigationBar on narrow screens', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final mockCloud = MockCloudStorageProvider();
    final controller = VaultAppController(
      sodium: sodium,
      crypto: crypto,
      autoLockDuration: null,
      biometricService: BiometricVaultService(
        authenticator: _NoOpBiometricAuth(),
        keyStore: _InMemoryKeyStore(),
      ),
    );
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

    // Navigate to Paramètres -> À propos & Sécurité
    await tester.tap(find.text('Paramètres'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -1000));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('open_about_security_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open_about_security_button')));
    await tester.pumpAndSettle();

    expect(find.text('À propos & Sécurité'), findsOneWidget);
    expect(find.text('Architecture 100 % Zero-Knowledge'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -1000));
    await tester.pumpAndSettle();
    expect(find.text('Licence libre GNU GPLv3'), findsOneWidget);
    expect(find.byKey(const Key('about_github_url_text')), findsOneWidget);
  });
}
