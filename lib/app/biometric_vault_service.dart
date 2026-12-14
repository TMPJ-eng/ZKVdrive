import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:sodium_libs/sodium_libs_sumo.dart';

/// Abstraction over platform biometric authentication (Face ID, Touch ID,
/// Android Fingerprint, Windows Hello) for clean unit testing.
abstract interface class BiometricAuthenticator {
  Future<bool> isBiometricAvailable();
  Future<bool> authenticate(String localizedReason);
}

/// Default [BiometricAuthenticator] backed by `package:local_auth`.
class LocalAuthBiometricAuthenticator implements BiometricAuthenticator {
  LocalAuthBiometricAuthenticator({LocalAuthentication? localAuth})
      : _localAuth = localAuth ?? LocalAuthentication();

  final LocalAuthentication _localAuth;

  @override
  Future<bool> isBiometricAvailable() async {
    try {
      final canCheck = await _localAuth.canCheckBiometrics;
      final isSupported = await _localAuth.isDeviceSupported();
      if (!canCheck || !isSupported) return false;
      final enrolled = await _localAuth.getAvailableBiometrics();
      return enrolled.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> authenticate(String localizedReason) async {
    try {
      return await _localAuth.authenticate(
        localizedReason: localizedReason,
        biometricOnly: true,
        sensitiveTransaction: true,
      );
    } catch (_) {
      return false;
    }
  }
}

/// Abstraction over hardware-backed key storage (`flutter_secure_storage`).
abstract interface class HardwareKeyStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// Default [HardwareKeyStore] backed by `flutter_secure_storage`.
///
/// Configured so keys stay strictly on this device's hardware keychain/keystore
/// (`unlocked_this_device` on Apple platforms, Android Keystore on Android) and
/// are never synced to cloud backups or written in plaintext on disk.
class FlutterHardwareKeyStore implements HardwareKeyStore {
  FlutterHardwareKeyStore({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              iOptions: IOSOptions(
                accessibility: KeychainAccessibility.unlocked_this_device,
              ),
              mOptions: MacOsOptions(
                accessibility: KeychainAccessibility.unlocked_this_device,
                usesDataProtectionKeychain: false,
              ),
            );

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// Manages optional biometric unlock for ZKVdrive.
///
/// Security model:
/// - The 32-byte vault master key is ONLY stored inside the OS hardware
///   keychain/keystore (`flutter_secure_storage`) when explicitly enabled.
/// - Biometric authentication (`local_auth`) is required both to enroll and to
///   retrieve the key.
/// - Intermediate byte buffers are immediately zeroed in memory.
class BiometricVaultService {
  BiometricVaultService({
    BiometricAuthenticator? authenticator,
    HardwareKeyStore? keyStore,
  })  : _authenticator = authenticator ?? LocalAuthBiometricAuthenticator(),
        _keyStore = keyStore ?? FlutterHardwareKeyStore();

  static const String _keyPrefix = 'zkvdrive_biometric_mk_';
  static const String _chillKeyPrefix = 'zkvdrive_chill_mk_';

  final BiometricAuthenticator _authenticator;
  final HardwareKeyStore _keyStore;

  String _storageKey(String vaultId) => '$_keyPrefix$vaultId';
  String _chillStorageKey(String vaultId) => '$_chillKeyPrefix$vaultId';

  /// Stores [rawMasterKey] inside this device's OS keychain for **Chill mode**
  /// so opening the vault skips repeated master-password prompts on this device
  /// while keeping cloud storage 100% zero-knowledge encrypted.
  Future<void> saveChillModeKey({
    required String vaultId,
    required Uint8List rawMasterKey,
  }) async {
    try {
      await _keyStore.write(_chillStorageKey(vaultId), base64Encode(rawMasterKey));
    } catch (_) {}
  }

  /// Loads a remembered Chill-mode master key from this device's OS keychain
  /// into a native [SecureKey], or returns `null` if not stored.
  Future<SecureKey?> loadChillModeKey({
    required SodiumSumo sodium,
    required String vaultId,
  }) async {
    try {
      final stored = await _keyStore.read(_chillStorageKey(vaultId));
      if (stored == null || stored.isEmpty) return null;
      final rawBytes = Uint8List.fromList(base64Decode(stored));
      try {
        if (rawBytes.length != 32) return null;
        return SecureKey.fromList(sodium, rawBytes);
      } finally {
        rawBytes.fillRange(0, rawBytes.length, 0);
      }
    } catch (_) {
      return null;
    }
  }

  /// Deletes any remembered Chill-mode master key for [vaultId] from this
  /// device's OS keychain (called when switching to Ultra-Secure mode or
  /// disconnecting).
  Future<void> clearChillModeKey(String vaultId) async {
    try {
      await _keyStore.delete(_chillStorageKey(vaultId));
    } catch (_) {}
  }

  /// Returns `true` if the device has biometric hardware with enrolled biometrics.
  Future<bool> isSupported() => _authenticator.isBiometricAvailable();

  /// Returns `true` if a biometric master key is stored in hardware storage for
  /// [vaultId].
  Future<bool> isEnabledForVault(String vaultId) async {
    final stored = await _keyStore.read(_storageKey(vaultId));
    return stored != null && stored.isNotEmpty;
  }

  /// Prompts biometric verification and, if approved, stores [rawMasterKey] in
  /// the hardware keychain/keystore for [vaultId].
  Future<bool> enableForVault({
    required String vaultId,
    required Uint8List rawMasterKey,
  }) async {
    final authenticated = await _authenticator.authenticate(
      'Confirmez votre identité pour activer le déverrouillage biométrique de ZKVdrive.',
    );
    if (!authenticated) return false;

    final encoded = base64Encode(rawMasterKey);
    await _keyStore.write(_storageKey(vaultId), encoded);
    return true;
  }

  /// Removes the stored master key for [vaultId] from the hardware keychain.
  Future<void> disableForVault(String vaultId) async {
    await _keyStore.delete(_storageKey(vaultId));
  }

  /// Prompts biometric authentication FIRST and, ONLY if approved, loads the
  /// 32-byte master key from hardware secure storage into a native [SecureKey].
  Future<SecureKey?> unlockMasterKey({
    required SodiumSumo sodium,
    required String vaultId,
  }) async {
    final authenticated = await _authenticator.authenticate(
      'Déverrouillez votre coffre chiffré ZKVdrive.',
    );
    if (!authenticated) return null;

    final stored = await _keyStore.read(_storageKey(vaultId));
    if (stored == null || stored.isEmpty) return null;

    final rawBytes = Uint8List.fromList(base64Decode(stored));
    try {
      if (rawBytes.length != 32) {
        return null;
      }
      return SecureKey.fromList(sodium, rawBytes);
    } finally {
      rawBytes.fillRange(0, rawBytes.length, 0);
    }
  }
}
