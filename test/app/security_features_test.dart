import 'dart:convert';
import 'dart:ffi' as ffi;
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium_sumo.dart' as sodium_vm;
import 'package:sodium_libs/sodium_libs_sumo.dart';
import 'package:zkvdrive/app/account_profile.dart';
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
        accountStore: InMemoryAccountRegistryStore(),
        biometricService: BiometricVaultService(
          authenticator: _FakeBiometricAuthenticator()..available = false,
          keyStore: _InMemoryHardwareKeyStore(),
        ),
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

      // Wait until auto-lock completes (resilient on busy CI runners).
      for (var i = 0; i < 40 && controller.stage != AppStage.unlockVault; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }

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

  group('Multi-vault instant switching (in-memory session cache)', () {
    test('switches between two unlocked vaults without re-entering password and wipes all on lock', () async {
      final cloudA = MockCloudStorageProvider();
      final cloudB = MockCloudStorageProvider();

      final controller = VaultAppController(
        sodium: sodium,
        crypto: crypto,
        autoLockDuration: const Duration(minutes: 5),
      );
      addTearDown(controller.dispose);

      final accA = await controller.addGoogleDriveAccount(label: 'Drive Perso');
      final accB = await controller.addGoogleDriveAccount(label: 'Drive Pro');

      // Unlock Vault A and create a folder
      await controller.connectProvider(cloudA, account: accA);
      await controller.createVault(
        'PassVaultA#2026!',
        profile: Argon2Profile.interactive,
      );
      controller.confirmRecoveryKeySaved();
      await controller.createFolder(name: 'Perso Docs');
      expect(controller.isAccountUnlockedInSession(accA.id), isTrue);

      // Switch to Vault B and create a different folder
      await controller.connectProvider(cloudB, account: accB);
      await controller.createVault(
        'PassVaultB#2026!',
        profile: Argon2Profile.interactive,
      );
      controller.confirmRecoveryKeySaved();
      await controller.createFolder(name: 'Pro Contracts');
      expect(controller.unlockedSessionCount, equals(2));

      // Instant switch back to Vault A (NO password re-entry!)
      final switched = controller.trySwitchToUnlockedAccount(accA);
      expect(switched, isTrue);
      expect(controller.activeAccount?.id, equals(accA.id));
      expect(controller.stage, equals(AppStage.unlocked));
      expect(
        controller.currentIndex!.folders.map((f) => f.name),
        equals(['Perso Docs']),
      );

      // Instant switch back to Vault B
      expect(controller.trySwitchToUnlockedAccount(accB), isTrue);
      expect(
        controller.currentIndex!.folders.map((f) => f.name),
        equals(['Pro Contracts']),
      );

      // Locking the app MUST zero & clear ALL cached vault sessions in RAM
      await controller.lockVault();
      expect(controller.unlockedSessionCount, equals(0));
      expect(controller.isAccountUnlockedInSession(accA.id), isFalse);
      expect(controller.isAccountUnlockedInSession(accB.id), isFalse);
      expect(controller.trySwitchToUnlockedAccount(accA), isFalse);
    });

    test('syncFolderToVaults mirrors folder tree to Drive 2 + Local 3 with independent keys and skips duplicates', () async {
      final drive1 = MockCloudStorageProvider();
      final drive2 = MockCloudStorageProvider();
      final local3 = MockCloudStorageProvider();

      final controller = VaultAppController(
        sodium: sodium,
        crypto: crypto,
        autoLockDuration: const Duration(minutes: 5),
      );
      addTearDown(controller.dispose);

      final acc1 = await controller.addGoogleDriveAccount(label: 'Drive 1');
      final acc2 = await controller.addGoogleDriveAccount(label: 'Drive 2');
      final acc3 = await controller.addLocalFolderAccount(
        label: 'Local 3',
        folderPath: '/tmp/local3',
      );

      // Unlock Drive 2 & Local 3 with different passwords
      await controller.connectProvider(drive2, account: acc2);
      await controller.createVault(
        'Drive2Secret#2026!',
        profile: Argon2Profile.interactive,
      );
      controller.confirmRecoveryKeySaved();

      await controller.connectProvider(local3, account: acc3);
      await controller.createVault(
        'Local3Secret#2026!',
        profile: Argon2Profile.interactive,
      );
      controller.confirmRecoveryKeySaved();

      // Unlock Drive 1 and populate a folder with a nested file
      await controller.connectProvider(drive1, account: acc1);
      await controller.createVault(
        'Drive1Secret#2026!',
        profile: Argon2Profile.interactive,
      );
      controller.confirmRecoveryKeySaved();

      final rootFolder = await controller.createFolder(name: 'Projets');
      final subFolder = await controller.createFolder(
        name: '2026',
        parentId: rootFolder!.id,
      );
      final payload = Uint8List.fromList(utf8.encode('secret multi-drive data'));
      await controller.uploadFile(
        name: 'plan.txt',
        plaintextStream: Stream.value(payload),
        plaintextSize: payload.length,
        mimeType: 'text/plain',
        folderId: subFolder!.id,
      );

      // Mirror "Projets" from Drive 1 -> Drive 2 + Local 3 simultaneously
      final firstSync = await controller.syncFolderToVaults(
        sourceFolderId: rootFolder.id,
        targetAccountIds: [acc2.id, acc3.id],
      );
      expect(firstSync.errors, isEmpty);
      expect(firstSync.targetVaultCount, equals(2));
      expect(firstSync.copiedFiles, equals(2));
      expect(firstSync.skippedFiles, equals(0));

      // Verify Drive 2 received and can decrypt plan.txt
      expect(controller.trySwitchToUnlockedAccount(acc2), isTrue);
      final fileOnDrive2 = controller.currentIndex!.files.single;
      expect(fileOnDrive2.name, equals('plan.txt'));
      final decrypted2 = await controller.downloadFileBytes(fileOnDrive2);
      expect(utf8.decode(decrypted2), equals('secret multi-drive data'));

      // Verify Local 3 received and can decrypt plan.txt
      expect(controller.trySwitchToUnlockedAccount(acc3), isTrue);
      final fileOnLocal3 = controller.currentIndex!.files.single;
      expect(fileOnLocal3.name, equals('plan.txt'));
      final decrypted3 = await controller.downloadFileBytes(fileOnLocal3);
      expect(utf8.decode(decrypted3), equals('secret multi-drive data'));

      // Re-running mirror from Drive 1 skips identical files (0 redundant uploads)
      expect(controller.trySwitchToUnlockedAccount(acc1), isTrue);
      final secondSync = await controller.syncFolderToVaults(
        sourceFolderId: rootFolder.id,
        targetAccountIds: [acc2.id, acc3.id],
      );
      expect(secondSync.copiedFiles, equals(0));
      expect(secondSync.skippedFiles, equals(2));
    });

    test('automatic multi-vault backup replicates uploads with independent keys, ignores deletions, and catches up on unlock', () async {
      final drive1 = MockCloudStorageProvider();
      final drive2 = MockCloudStorageProvider();

      final controller = VaultAppController(
        sodium: sodium,
        crypto: crypto,
        autoLockDuration: const Duration(minutes: 5),
      );
      addTearDown(controller.dispose);

      final acc1 = await controller.addGoogleDriveAccount(label: 'Drive 1');
      final acc2 = await controller.addGoogleDriveAccount(label: 'Drive 2');

      // Unlock Drive 2 first with its own distinct password
      await controller.connectProvider(drive2, account: acc2);
      await controller.createVault(
        'BackupDrive2Key#2026!',
        profile: Argon2Profile.interactive,
      );
      controller.confirmRecoveryKeySaved();

      // Unlock Drive 1 with a different password and enable auto-backup -> Drive 2
      await controller.connectProvider(drive1, account: acc1);
      await controller.createVault(
        'PrimaryDrive1Key#2026!',
        profile: Argon2Profile.interactive,
      );
      controller.confirmRecoveryKeySaved();
      await controller.setAutoMirrorTargets(acc1.id, [acc2.id]);

      // Upload a file inside a folder on Drive 1 -> MUST auto-replicate to Drive 2!
      final folder = await controller.createFolder(name: 'Factures');
      final bytes = Uint8List.fromList(utf8.encode('facture-2026-secret'));
      await controller.uploadFile(
        name: 'facture.txt',
        plaintextStream: Stream.value(bytes),
        plaintextSize: bytes.length,
        mimeType: 'text/plain',
        folderId: folder!.id,
      );

      // Delete from Drive 1 -> Drive 2 backup MUST remain intact!
      final fileOnDrive1 = controller.currentIndex!.files.single;
      await controller.deleteFile(fileOnDrive1.id);
      expect(controller.currentIndex!.files, isEmpty);

      // Verify Drive 2 automatically got the folder + decrypted file intact!
      expect(controller.trySwitchToUnlockedAccount(acc2), isTrue);
      expect(
        controller.currentIndex!.folders.map((f) => f.name),
        contains('Factures'),
      );
      final backupFile = controller.currentIndex!.files.single;
      expect(backupFile.name, equals('facture.txt'));
      final decryptedBackup = await controller.downloadFileBytes(backupFile);
      expect(utf8.decode(decryptedBackup), equals('facture-2026-secret'));
    });

    test('Chill mode auto-unlocks across app restarts and Ultra-Secure mode forgets remembered key', () async {
      final sharedCloud = MockCloudStorageProvider();
      final deviceKeyStore = _InMemoryHardwareKeyStore();
      final fakeAuth = _FakeBiometricAuthenticator()
        ..available = false
        ..shouldApprove = false;
      final biometric = BiometricVaultService(
        authenticator: fakeAuth,
        keyStore: deviceKeyStore,
      );

      // Session 1: New accounts default to Ultra-Secure, user opts into Chill mode
      final ctrl1 = VaultAppController(
        sodium: sodium,
        crypto: crypto,
        biometricService: biometric,
      );
      addTearDown(ctrl1.dispose);

      final acc = await ctrl1.addGoogleDriveAccount(label: 'Mon Drive Chill');
      expect(acc.securityMode, equals(VaultSecurityMode.ultraSecure));
      await ctrl1.connectProvider(sharedCloud, account: acc);
      await ctrl1.setSecurityMode(VaultSecurityMode.chill);
      expect(ctrl1.securityMode, equals(VaultSecurityMode.chill));
      expect(ctrl1.autoLockDuration, isNull);

      await ctrl1.createVault(
        'My10DigitPass!99',
        profile: Argon2Profile.interactive,
      );
      ctrl1.confirmRecoveryKeySaved();
      await ctrl1.createFolder(name: 'Perso');

      final chillAcc = acc.copyWith(securityMode: VaultSecurityMode.chill);

      // Session 2 (simulated app restart): connects in Chill mode -> opens straight to unlocked!
      final ctrl2 = VaultAppController(
        sodium: sodium,
        crypto: crypto,
        biometricService: biometric,
      );
      addTearDown(ctrl2.dispose);

      await ctrl2.connectProvider(sharedCloud, account: chillAcc);
      expect(ctrl2.stage, equals(AppStage.unlocked));
      expect(
        ctrl2.currentIndex!.folders.map((f) => f.name),
        contains('Perso'),
      );

      // Switch to Ultra-Secure mode -> clears remembered key & enables auto-lock
      await ctrl2.setSecurityMode(VaultSecurityMode.ultraSecure);
      expect(ctrl2.securityMode, equals(VaultSecurityMode.ultraSecure));
      expect(ctrl2.autoLockDuration, isNotNull);

      // Session 3 (simulated app restart in Ultra-Secure mode): MUST prompt for password!
      final ctrl3 = VaultAppController(
        sodium: sodium,
        crypto: crypto,
        biometricService: biometric,
      );
      addTearDown(ctrl3.dispose);

      await ctrl3.connectProvider(
        sharedCloud,
        account: acc.copyWith(securityMode: VaultSecurityMode.ultraSecure),
      );
      expect(ctrl3.stage, equals(AppStage.unlockVault));
    });

    test('detects blob-swapping attack via authenticated ciphertextSha256 in index.enc', () async {
      final cloud = MockCloudStorageProvider();
      await cloud.connect();
      final vault = VaultManager(storage: cloud, crypto: crypto);
      addTearDown(vault.lock);

      await vault.createVault('SwapTest#2026!', profile: Argon2Profile.interactive);
      final bytesA = Uint8List.fromList(utf8.encode('document A'));
      final bytesB = Uint8List.fromList(utf8.encode('document B'));

      final fileA = await vault.uploadFile(
        name: 'a.txt',
        plaintextStream: Stream.value(bytesA),
        plaintextSize: bytesA.length,
      );
      final fileB = await vault.uploadFile(
        name: 'b.txt',
        plaintextStream: Stream.value(bytesB),
        plaintextSize: bytesB.length,
      );
      expect(fileA.ciphertextSha256, isNotNull);
      expect(fileB.ciphertextSha256, isNotNull);

      // Attacker with write access to cloud swaps blobs/<fileA.id>.enc with blobs/<fileB.id>.enc
      final blobBBytes = await cloud.downloadStream(fileB.blobPath).fold<List<int>>(
            <int>[],
            (acc, chunk) => acc..addAll(chunk),
          );
      await cloud.uploadStream(
        remotePath: fileA.blobPath,
        dataStream: Stream.value(Uint8List.fromList(blobBBytes)),
      );

      // Downloading fileA MUST fail with CorruptedDataException!
      await expectLater(
        vault.downloadFile(fileA.id).toList(),
        throwsA(isA<CorruptedDataException>()),
      );
    });

    test('background upload to Vault A continues uninterrupted after switching to Vault B', () async {
      final cloudA = MockCloudStorageProvider();
      final cloudB = MockCloudStorageProvider();
      final controller = VaultAppController(
        sodium: sodium,
        crypto: crypto,
        autoLockDuration: const Duration(minutes: 5),
        accountStore: InMemoryAccountRegistryStore(),
      );
      addTearDown(controller.dispose);

      final accA = await controller.addGoogleDriveAccount(label: 'Drive A');
      final accB = await controller.addGoogleDriveAccount(label: 'Drive B');

      await controller.connectProvider(cloudA, account: accA);
      await controller.createVault('PassA#2026!', profile: Argon2Profile.interactive);
      controller.confirmRecoveryKeySaved();

      await controller.connectProvider(cloudB, account: accB);
      await controller.createVault('PassB#2026!', profile: Argon2Profile.interactive);
      controller.confirmRecoveryKeySaved();

      // Active UI is currently on Vault B, while background upload targets Vault A
      expect(controller.activeAccount?.id, equals(accB.id));
      final folderA = await controller.createFolder(
        name: 'UploadsFromA',
        accountId: accA.id,
      );
      final bytes = Uint8List.fromList(utf8.encode('background-file-for-A'));
      await controller.uploadFile(
        name: 'bg.txt',
        plaintextStream: Stream.value(bytes),
        plaintextSize: bytes.length,
        mimeType: 'text/plain',
        folderId: folderA!.id,
        accountId: accA.id,
      );

      // Vault B MUST stay completely clean
      expect(controller.currentIndex!.files, isEmpty);
      expect(controller.currentIndex!.folders, isEmpty);

      // Switch back to Vault A -> folder & file are right there!
      expect(controller.trySwitchToUnlockedAccount(accA), isTrue);
      expect(
        controller.currentIndex!.folders.map((f) => f.name),
        equals(['UploadsFromA']),
      );
      expect(
        controller.currentIndex!.files.map((f) => f.name),
        equals(['bg.txt']),
      );
    });
  });
}
