import 'dart:convert';
import 'dart:typed_data';

import 'crypto_exceptions.dart';

/// Supported Argon2id cost profiles mapped to libsodium recommended constants.
enum Argon2Profile {
  /// Fast interactive unlocking (libsodium `OPSLIMIT_INTERACTIVE` /
  /// `MEMLIMIT_INTERACTIVE`). Well suited for mobile devices.
  interactive,

  /// Stronger offline resistance (libsodium `OPSLIMIT_MODERATE` /
  /// `MEMLIMIT_MODERATE`). Recommended default for vaults.
  moderate,
}

/// Argon2id key derivation parameters stored in `vault.json`.
class KdfParams {
  const KdfParams({
    required this.algorithm,
    required this.salt,
    required this.opsLimit,
    required this.memLimit,
  });

  static const String argon2idAlgorithm = 'argon2id13';

  final String algorithm;
  final Uint8List salt;
  final int opsLimit;
  final int memLimit;

  Map<String, dynamic> toJson() => {
        'algorithm': algorithm,
        'salt': base64Encode(salt),
        'opsLimit': opsLimit,
        'memLimit': memLimit,
      };

  factory KdfParams.fromJson(Map<String, dynamic> json) {
    final algorithm = json['algorithm'];
    final saltB64 = json['salt'];
    final opsLimit = json['opsLimit'];
    final memLimit = json['memLimit'];

    if (algorithm is! String ||
        algorithm != argon2idAlgorithm ||
        saltB64 is! String ||
        opsLimit is! int ||
        memLimit is! int) {
      throw const CorruptedDataException('Invalid KDF parameters in vault.json.');
    }

    try {
      return KdfParams(
        algorithm: algorithm,
        salt: Uint8List.fromList(base64Decode(saltB64)),
        opsLimit: opsLimit,
        memLimit: memLimit,
      );
    } on FormatException catch (e) {
      throw CorruptedDataException('Invalid base64 salt in vault.json.', e);
    }
  }
}

/// AEAD-encrypted binary payload (nonce + ciphertext with Poly1305 tag).
class EncryptedBlob {
  const EncryptedBlob({
    required this.algorithm,
    required this.nonce,
    required this.ciphertext,
  });

  static const String xchacha20Poly1305Algorithm = 'xchacha20poly1305';

  final String algorithm;
  final Uint8List nonce;
  final Uint8List ciphertext;

  Map<String, dynamic> toJson() => {
        'algorithm': algorithm,
        'nonce': base64Encode(nonce),
        'ciphertext': base64Encode(ciphertext),
      };

  factory EncryptedBlob.fromJson(Map<String, dynamic> json) {
    final algorithm = json['algorithm'];
    final nonceB64 = json['nonce'];
    final ciphertextB64 = json['ciphertext'];

    if (algorithm is! String ||
        algorithm != xchacha20Poly1305Algorithm ||
        nonceB64 is! String ||
        ciphertextB64 is! String) {
      throw const CorruptedDataException('Invalid encrypted blob in vault.json.');
    }

    try {
      return EncryptedBlob(
        algorithm: algorithm,
        nonce: Uint8List.fromList(base64Decode(nonceB64)),
        ciphertext: Uint8List.fromList(base64Decode(ciphertextB64)),
      );
    } on FormatException catch (e) {
      throw CorruptedDataException(
        'Invalid base64 payload in vault.json.',
        e,
      );
    }
  }
}

/// Serializable `vault.json` configuration storing public KDF parameters and
/// encrypted copies of the 32-byte vault master key.
class VaultConfig {
  const VaultConfig({
    required this.version,
    required this.vaultId,
    required this.kdf,
    required this.masterKeyEncrypted,
    required this.recoveryKeyEncrypted,
    required this.createdAt,
  });

  static const int currentVersion = 1;

  final int version;
  final String vaultId;
  final KdfParams kdf;
  final EncryptedBlob masterKeyEncrypted;
  final EncryptedBlob recoveryKeyEncrypted;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'version': version,
        'vaultId': vaultId,
        'kdf': kdf.toJson(),
        'masterKeyEncrypted': masterKeyEncrypted.toJson(),
        'recoveryKeyEncrypted': recoveryKeyEncrypted.toJson(),
        'createdAt': createdAt.toUtc().toIso8601String(),
      };

  String toJsonString({bool pretty = false}) => pretty
      ? const JsonEncoder.withIndent('  ').convert(toJson())
      : jsonEncode(toJson());

  factory VaultConfig.fromJson(Map<String, dynamic> json) {
    final version = json['version'];
    if (version is! int || version != currentVersion) {
      throw CorruptedDataException(
        'Unsupported vault.json schema version: $version.',
      );
    }

    final vaultId = json['vaultId'];
    final kdfRaw = json['kdf'];
    final masterRaw = json['masterKeyEncrypted'];
    final recoveryRaw = json['recoveryKeyEncrypted'];
    final createdAtRaw = json['createdAt'];

    if (vaultId is! String ||
        vaultId.isEmpty ||
        kdfRaw is! Map<String, dynamic> ||
        masterRaw is! Map<String, dynamic> ||
        recoveryRaw is! Map<String, dynamic> ||
        createdAtRaw is! String) {
      throw const CorruptedDataException('Malformed vault.json structure.');
    }

    final createdAt = DateTime.tryParse(createdAtRaw);
    if (createdAt == null) {
      throw const CorruptedDataException('Invalid createdAt timestamp.');
    }

    return VaultConfig(
      version: version,
      vaultId: vaultId,
      kdf: KdfParams.fromJson(kdfRaw),
      masterKeyEncrypted: EncryptedBlob.fromJson(masterRaw),
      recoveryKeyEncrypted: EncryptedBlob.fromJson(recoveryRaw),
      createdAt: createdAt.toUtc(),
    );
  }

  factory VaultConfig.fromJsonString(String source) {
    try {
      final decoded = jsonDecode(source);
      if (decoded is! Map<String, dynamic>) {
        throw const CorruptedDataException('vault.json must be a JSON object.');
      }
      return VaultConfig.fromJson(decoded);
    } on FormatException catch (e) {
      throw CorruptedDataException('Invalid JSON in vault.json.', e);
    }
  }
}
