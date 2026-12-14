import 'dart:convert';
import 'dart:ffi' as ffi;
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium_sumo.dart' as sodium_vm;
import 'package:sodium_libs/sodium_libs_sumo.dart';
import 'package:zkvdrive/app/biometric_vault_service.dart';
import 'package:zkvdrive/app/vault_app_controller.dart';
import 'package:zkvdrive/core/crypto/crypto.dart';
import 'package:zkvdrive/core/vault/vault.dart';

import '../core/storage/mock_cloud_storage_provider.dart';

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

class _FakeBiometricAuthenticator implements BiometricAuthenticator {
  bool available = true;
  bool shouldApprove = true;
  int promptCount = 0;

  @override
  Future<bool> isBiometricAvailable() async => available;

  @override
  Future<bool> authenticate(String localizedReason) async {
    promptCount++;
    return shouldApprove;
  }
}

class _InMemoryHardwareKeyStore implements HardwareKeyStore {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }
}

void main() {
  late SodiumSumo sodium;
  late VaultCryptoEngine crypto;

  setUpAll(() async {
    sodium = await sodium_vm.SodiumSumoInit.init(_openTestLibsodium);
    crypto = VaultCryptoEngine(sodium);
  });

  group('Biometric unlock via hardware keychain', () {
    test('enables biometrics, unlocks after lock, rejects denied prompt, and clears on disable', () async {
      final cloud = MockCloudStorageProvider();
      final auth = _FakeBiometricAuthenticator();
      final keyStore = _InMemoryHardwareKeyStore();
      final bioService = BiometricVaultService(
        authenticator: auth,
        keyStore: keyStore,
      );

      final controller = VaultAppController(
        sodium: sodium,
        crypto: crypto,
        biometricService: bioService,
        autoLockDuration: null,
      );
      addTearDown(controller.dispose);

      await controller.connectProvider(cloud);
      await controller.createVault(
        'StrongPass#2026!',
        profile: Argon2Profile.interactive,
      );
      controller.confirmRecoveryKeySaved();
      expect(controller.biometricSupported, isTrue);
      expect(controller.biometricEnabled, isFalse);

      // Enable biometrics -> prompts auth and writes key to hardware store
      final enabled = await controller.setBiometricUnlockEnabled(true);
      expect(enabled, isTrue);
      expect(controller.biometricEnabled, isTrue);
      expect(keyStore.values.length, equals(1));
      expect(auth.promptCount, equals(1));

      // Lock vault -> master key cleared in RAM, biometric option still available
      await controller.lockVault();
      expect(controller.stage, equals(AppStage.unlockVault));
      expect(controller.vaultManager!.isUnlocked, isFalse);
      expect(controller.biometricEnabled, isTrue);

      // Denied biometric prompt keeps vault locked
      auth.shouldApprove = false;
      await controller.unlockWithBiometrics();
      expect(controller.stage, equals(AppStage.unlockVault));
      expect(controller.errorMessage, isNotNull);

      // Approved biometric prompt unlocks vault without password
      auth.shouldApprove = true;
      await controller.unlockWithBiometrics();
      expect(controller.stage, equals(AppStage.unlocked));
      expect(controller.vaultManager!.isUnlocked, isTrue);

      // Disabling biometrics removes key from hardware keychain immediately
      await controller.setBiometricUnlockEnabled(false);
      expect(controller.biometricEnabled, isFalse);
      expect(keyStore.values, isEmpty);
    });
  });

  group('Inactivity auto-lock & temp cache purge', () {
    test('automatically locks vault and wipes SecureTempCache after inactivity timeout', () async {
      final cloud = MockCloudStorageProvider();
      final controller = VaultAppController(
        sodium: sodium,
        crypto: crypto,
        autoLockDuration: const Duration(milliseconds: 80),
      );
      addTearDown(controller.dispose);

      await controller.connectProvider(cloud);
      await controller.createVault(
        'AutoLock#2026!',
        profile: Argon2Profile.interactive,
      );
      controller.confirmRecoveryKeySaved();
      expect(controller.stage, equals(AppStage.unlocked));

      // Simulate an ephemeral preview file written to SecureTempCache
      final tempFile = await controller.tempCache.writeEphemeral(
        'secret_preview.pdf',
        Uint8List.fromList(utf8.encode('%PDF-1.7-secret')),
      );
      expect(await tempFile.exists(), isTrue);

      // Wait past inactivity duration
      await Future<void>.delayed(const Duration(milliseconds: 160));

      expect(controller.stage, equals(AppStage.unlockVault));
      expect(controller.vaultManager!.isUnlocked, isFalse);
      expect(await tempFile.exists(), isFalse);
    });
  });

  group('Foreground auto-sync across devices', () {
    test('handleAppResumed pulls files uploaded from another device', () async {
      final sharedCloud = MockCloudStorageProvider();
      await sharedCloud.connect();

      // Device 1 (PC) creates vault
      final pc = VaultManager(storage: sharedCloud, crypto: crypto);
      await pc.createVault(
        'SyncPass#2026!',
        profile: Argon2Profile.interactive,
      );

      // Device 2 (iPhone UI controller) unlocks the same vault
      final iphoneController = VaultAppController(
        sodium: sodium,
        crypto: crypto,
        autoLockDuration: const Duration(minutes: 5),
      );
      addTearDown(() {
        pc.lock();
        iphoneController.dispose();
      });

      await iphoneController.connectProvider(sharedCloud);
      await iphoneController.unlockWithPassword('SyncPass#2026!');
      expect(iphoneController.currentIndex!.files, isEmpty);

      // PC uploads a new file while iPhone is in background
      final bytes = Uint8List.fromList(utf8.encode('hello from PC'));
      await pc.uploadFile(
        name: 'added_from_pc.txt',
        plaintextStream: Stream.value(bytes),
        plaintextSize: bytes.length,
      );

      // iPhone returns to foreground -> auto-sync fetches the new file!
      await iphoneController.handleAppResumed();
      expect(
        iphoneController.currentIndex!.files.map((f) => f.name),
        equals(['added_from_pc.txt']),
      );
    });
  });
}
