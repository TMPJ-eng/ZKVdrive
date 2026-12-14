import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:sodium_libs/sodium_libs_sumo.dart';

import 'crypto_exceptions.dart';
import 'recovery_key.dart';
import 'vault_config.dart';

/// Result returned when creating a brand-new encrypted vault.
///
/// The caller owns [masterKey] and MUST call `masterKey.dispose()` when the
/// vault is locked or closed.
class VaultCreationResult {
  const VaultCreationResult({
    required this.config,
    required this.masterKey,
    required this.recoveryKey,
  });

  final VaultConfig config;
  final SecureKey masterKey;
  final String recoveryKey;
}

/// Zero-knowledge cryptographic engine for ZKVdrive.
///
/// Built exclusively on audited libsodium primitives via `package:sodium`:
/// - Key derivation: Argon2id (`crypto_pwhash_ALG_ARGON2ID13`)
/// - Master key & metadata AEAD: XChaCha20-Poly1305 (`crypto_aead_xchacha20poly1305_ietf`)
/// - Streaming file encryption: `crypto_secretstream_xchacha20poly1305` (64 KiB chunks)
/// - Subkey derivation: BLAKE2b KDF (`crypto_kdf_derive_from_key`)
///
/// This module has zero UI / Flutter dependencies.
class VaultCryptoEngine {
  VaultCryptoEngine(this._sodium);

  /// Plaintext chunk size used for streaming file encryption (64 KiB).
  static const int fileChunkSize = 64 * 1024;

  static const int _metadataFormatVersion = 1;
  static const String _fileKdfContext = 'ZKVFILES';
  static const String _metadataKdfContext = 'ZKVMETAD';

  final SodiumSumo _sodium;

  /// Creates a new vault:
  /// 1. Generates a random 32-byte vault master key.
  /// 2. Derives a wrapping key from [masterPassword] + 16-byte random salt via Argon2id.
  /// 3. Encrypts the master key with the password-derived key (XChaCha20-Poly1305).
  /// 4. Generates a 256-bit human-readable recovery key and encrypts a second
  ///    copy of the same master key with it.
  /// 5. Returns the serializable [VaultConfig] (`vault.json`), the unlocked
  ///    [SecureKey], and the one-time [VaultCreationResult.recoveryKey].
  VaultCreationResult createVault(
    String masterPassword, {
    Argon2Profile profile = Argon2Profile.moderate,
  }) {
    if (masterPassword.isEmpty) {
      throw ArgumentError.value(
        masterPassword,
        'masterPassword',
        'Master password must not be empty.',
      );
    }

    final vaultId = _generateVaultId();
    final salt = _sodium.randombytes.buf(_sodium.crypto.pwhash.saltBytes);
    final (opsLimit, memLimit) = _resolveArgon2Limits(profile);

    final masterKey = _sodium.crypto.kdf.keygen();
    try {
      final passwordKey = _derivePasswordKey(
        password: masterPassword,
        salt: salt,
        opsLimit: opsLimit,
        memLimit: memLimit,
      );

      final EncryptedBlob masterKeyEncrypted;
      try {
        masterKeyEncrypted = _wrapKey(
          keyToWrap: masterKey,
          wrappingKey: passwordKey,
          aad: _masterKeyPasswordAad(vaultId),
        );
      } finally {
        passwordKey.dispose();
      }

      final recovery = RecoveryKeyCodec.generate(_sodium);
      final EncryptedBlob recoveryKeyEncrypted;
      try {
        recoveryKeyEncrypted = _wrapKey(
          keyToWrap: masterKey,
          wrappingKey: recovery.key,
          aad: _masterKeyRecoveryAad(vaultId),
        );
      } finally {
        recovery.key.dispose();
      }

      final config = VaultConfig(
        version: VaultConfig.currentVersion,
        vaultId: vaultId,
        kdf: KdfParams(
          algorithm: KdfParams.argon2idAlgorithm,
          salt: salt,
          opsLimit: opsLimit,
          memLimit: memLimit,
        ),
        masterKeyEncrypted: masterKeyEncrypted,
        recoveryKeyEncrypted: recoveryKeyEncrypted,
        createdAt: DateTime.now().toUtc(),
      );

      return VaultCreationResult(
        config: config,
        masterKey: masterKey,
        recoveryKey: recovery.formatted,
      );
    } catch (_) {
      masterKey.dispose();
      rethrow;
    }
  }

  /// Unlocks the vault master key from [config] using [masterPassword].
  ///
  /// Throws [InvalidPasswordException] if the password is incorrect.
  /// Throws [CorruptedDataException] if [config] has invalid KDF parameters.
  SecureKey unlockWithPassword(VaultConfig config, String masterPassword) {
    _validateKdfParams(config.kdf);

    final passwordKey = _derivePasswordKey(
      password: masterPassword,
      salt: config.kdf.salt,
      opsLimit: config.kdf.opsLimit,
      memLimit: config.kdf.memLimit,
    );

    try {
      return _unwrapKey(
        blob: config.masterKeyEncrypted,
        wrappingKey: passwordKey,
        aad: _masterKeyPasswordAad(config.vaultId),
      );
    } on SodiumException catch (e) {
      throw InvalidPasswordException(
        'Failed to decrypt vault master key with the provided password.',
        e,
      );
    } finally {
      passwordKey.dispose();
    }
  }

  /// Recovers the vault master key from [config] using the human-readable
  /// [recoveryKey].
  ///
  /// Throws [InvalidRecoveryKeyException] if [recoveryKey] is malformed, fails
  /// checksum validation, or cannot decrypt the master key.
  SecureKey unlockWithRecoveryKey(VaultConfig config, String recoveryKey) {
    final wrappingKey = RecoveryKeyCodec.decode(_sodium, recoveryKey);
    try {
      return _unwrapKey(
        blob: config.recoveryKeyEncrypted,
        wrappingKey: wrappingKey,
        aad: _masterKeyRecoveryAad(config.vaultId),
      );
    } on SodiumException catch (e) {
      throw InvalidRecoveryKeyException(
        'Recovery key does not match this vault.',
        e,
      );
    } finally {
      wrappingKey.dispose();
    }
  }

  /// Re-encrypts [masterKey] under a [newPassword] with a fresh Argon2id salt,
  /// returning an updated [VaultConfig] while preserving the existing recovery
  /// key wrapper and [VaultConfig.vaultId].
  VaultConfig changeMasterPassword({
    required VaultConfig config,
    required SecureKey masterKey,
    required String newPassword,
    Argon2Profile profile = Argon2Profile.moderate,
  }) {
    if (newPassword.isEmpty) {
      throw ArgumentError.value(
        newPassword,
        'newPassword',
        'New master password must not be empty.',
      );
    }

    final salt = _sodium.randombytes.buf(_sodium.crypto.pwhash.saltBytes);
    final (opsLimit, memLimit) = _resolveArgon2Limits(profile);
    final newPasswordKey = _derivePasswordKey(
      password: newPassword,
      salt: salt,
      opsLimit: opsLimit,
      memLimit: memLimit,
    );

    try {
      final newMasterKeyEncrypted = _wrapKey(
        keyToWrap: masterKey,
        wrappingKey: newPasswordKey,
        aad: _masterKeyPasswordAad(config.vaultId),
      );

      return VaultConfig(
        version: config.version,
        vaultId: config.vaultId,
        kdf: KdfParams(
          algorithm: KdfParams.argon2idAlgorithm,
          salt: salt,
          opsLimit: opsLimit,
          memLimit: memLimit,
        ),
        masterKeyEncrypted: newMasterKeyEncrypted,
        recoveryKeyEncrypted: config.recoveryKeyEncrypted,
        createdAt: config.createdAt,
      );
    } finally {
      newPasswordKey.dispose();
    }
  }

  /// Encrypts a file stream using `secretstream_xchacha20poly1305` in 64 KiB
  /// chunks, keeping memory usage constant even for multi-GB files.
  ///
  /// Binary output layout:
  /// `[24-byte secretstream header][encrypted chunk 1 (65553 B)]...[final encrypted chunk (<= 65553 B)]`
  Stream<Uint8List> encryptStream(
    Stream<List<int>> input, {
    required SecureKey masterKey,
  }) async* {
    final fileKey = _deriveFileSubkey(masterKey);
    try {
      final plainMessages = _chunkPlaintextStream(input);
      final cipherStream = _sodium.crypto.secretStream.pushEx(
        messageStream: plainMessages,
        key: fileKey,
      );

      await for (final frame in cipherStream) {
        yield frame.message;
      }
    } on SodiumException catch (e) {
      throw CorruptedDataException('Failed to encrypt file stream.', e);
    } finally {
      fileKey.dispose();
    }
  }

  /// Decrypts a file stream produced by [encryptStream] using
  /// `secretstream_xchacha20poly1305`, verifying per-chunk authentication tags
  /// and stream finalization (`TAG_FINAL`) in constant memory.
  ///
  /// Throws [CorruptedDataException] if the stream is tampered with, truncated,
  /// or decrypted with the wrong [masterKey].
  Stream<Uint8List> decryptStream(
    Stream<List<int>> input, {
    required SecureKey masterKey,
  }) async* {
    final fileKey = _deriveFileSubkey(masterKey);
    try {
      final cipherMessages = _frameCiphertextStream(input);
      final plainStream = _sodium.crypto.secretStream.pullEx(
        cipherStream: cipherMessages,
        key: fileKey,
      );

      await for (final frame in plainStream) {
        if (frame.message.isNotEmpty) {
          yield frame.message;
        }
      }
    } on SodiumException catch (e) {
      throw CorruptedDataException(
        'Encrypted file stream is corrupted, truncated, or uses the wrong key.',
        e,
      );
    } on StreamClosedEarlyException catch (e) {
      throw CorruptedDataException(
        'Encrypted file stream was truncated before TAG_FINAL.',
        e,
      );
    } finally {
      fileKey.dispose();
    }
  }

  /// Encrypts a JSON metadata object (e.g. vault directory/file index) using
  /// a domain-separated subkey and XChaCha20-Poly1305.
  ///
  /// Binary layout: `[1-byte version = 1][24-byte nonce][ciphertext + 16-byte tag]`
  Uint8List encryptMetadata(
    Map<String, dynamic> metadata, {
    required SecureKey masterKey,
    String? associatedData,
  }) {
    final metadataKey = _deriveMetadataSubkey(masterKey);
    try {
      final aead = _sodium.crypto.aeadXChaCha20Poly1305IETF;
      final plaintext = Uint8List.fromList(utf8.encode(jsonEncode(metadata)));
      final nonce = _sodium.randombytes.buf(aead.nonceBytes);
      final ciphertext = aead.encrypt(
        message: plaintext,
        nonce: nonce,
        key: metadataKey,
        additionalData: _metadataAad(associatedData),
      );

      final result = Uint8List(1 + nonce.length + ciphertext.length)
        ..[0] = _metadataFormatVersion
        ..setRange(1, 1 + nonce.length, nonce)
        ..setRange(1 + nonce.length, 1 + nonce.length + ciphertext.length, ciphertext);
      return result;
    } finally {
      metadataKey.dispose();
    }
  }

  /// Decrypts a JSON metadata object encrypted by [encryptMetadata].
  ///
  /// Throws [CorruptedDataException] if the payload is malformed, tampered
  /// with, uses mismatched [associatedData], or uses the wrong [masterKey].
  Map<String, dynamic> decryptMetadata(
    Uint8List encrypted, {
    required SecureKey masterKey,
    String? associatedData,
  }) {
    final aead = _sodium.crypto.aeadXChaCha20Poly1305IETF;
    final minLength = 1 + aead.nonceBytes + aead.aBytes;
    if (encrypted.length < minLength) {
      throw const CorruptedDataException('Encrypted metadata payload is too short.');
    }

    final version = encrypted[0];
    if (version != _metadataFormatVersion) {
      throw CorruptedDataException(
        'Unsupported encrypted metadata format version: $version.',
      );
    }

    final nonceEnd = 1 + aead.nonceBytes;
    final nonce = Uint8List.sublistView(encrypted, 1, nonceEnd);
    final ciphertext = Uint8List.sublistView(encrypted, nonceEnd);

    final metadataKey = _deriveMetadataSubkey(masterKey);
    try {
      final plaintext = aead.decrypt(
        cipherText: ciphertext,
        nonce: nonce,
        key: metadataKey,
        additionalData: _metadataAad(associatedData),
      );

      final decoded = jsonDecode(utf8.decode(plaintext));
      if (decoded is! Map<String, dynamic>) {
        throw const CorruptedDataException(
          'Decrypted metadata is not a JSON object.',
        );
      }
      return decoded;
    } on SodiumException catch (e) {
      throw CorruptedDataException(
        'Failed to authenticate or decrypt metadata.',
        e,
      );
    } on FormatException catch (e) {
      throw CorruptedDataException('Decrypted metadata is not valid JSON.', e);
    } finally {
      metadataKey.dispose();
    }
  }

  /// Breaks an arbitrary plaintext byte stream into fixed 64 KiB chunks with
  /// 1-chunk lookahead so the final chunk carries [SecretStreamMessageTag.finalPush].
  Stream<SecretStreamPlainMessage> _chunkPlaintextStream(
    Stream<List<int>> input,
  ) async* {
    var buffer = Uint8List(fileChunkSize);
    var offset = 0;
    Uint8List? pendingChunk;

    await for (final data in input) {
      var dataOffset = 0;
      while (dataOffset < data.length) {
        final remainingSpace = fileChunkSize - offset;
        final toCopy = (data.length - dataOffset) < remainingSpace
            ? (data.length - dataOffset)
            : remainingSpace;

        buffer.setRange(offset, offset + toCopy, data, dataOffset);
        offset += toCopy;
        dataOffset += toCopy;

        if (offset == fileChunkSize) {
          if (pendingChunk != null) {
            yield SecretStreamPlainMessage(
              pendingChunk,
              tag: SecretStreamMessageTag.message,
            );
          }
          pendingChunk = buffer;
          buffer = Uint8List(fileChunkSize);
          offset = 0;
        }
      }
    }

    if (pendingChunk != null && offset > 0) {
      yield SecretStreamPlainMessage(
        pendingChunk,
        tag: SecretStreamMessageTag.message,
      );
      yield SecretStreamPlainMessage(
        Uint8List.sublistView(buffer, 0, offset),
        tag: SecretStreamMessageTag.finalPush,
      );
    } else if (pendingChunk != null) {
      yield SecretStreamPlainMessage(
        pendingChunk,
        tag: SecretStreamMessageTag.finalPush,
      );
    } else {
      yield SecretStreamPlainMessage(
        Uint8List.sublistView(buffer, 0, offset),
        tag: SecretStreamMessageTag.finalPush,
      );
    }
  }

  /// Re-frames an arbitrary encrypted byte stream into the 24-byte header
  /// followed by exact `(fileChunkSize + aBytes)` encrypted frames.
  Stream<SecretStreamCipherMessage> _frameCiphertextStream(
    Stream<List<int>> input,
  ) async* {
    final headerBytes = _sodium.crypto.secretStream.headerBytes;
    final encryptedChunkSize = fileChunkSize + _sodium.crypto.secretStream.aBytes;

    var headerSent = false;
    var buffer = Uint8List(headerBytes);
    var offset = 0;

    await for (final data in input) {
      var dataOffset = 0;
      while (dataOffset < data.length) {
        final targetSize = headerSent ? encryptedChunkSize : headerBytes;
        final remainingSpace = targetSize - offset;
        final toCopy = (data.length - dataOffset) < remainingSpace
            ? (data.length - dataOffset)
            : remainingSpace;

        buffer.setRange(offset, offset + toCopy, data, dataOffset);
        offset += toCopy;
        dataOffset += toCopy;

        if (offset == targetSize) {
          yield SecretStreamCipherMessage(buffer);
          headerSent = true;
          buffer = Uint8List(encryptedChunkSize);
          offset = 0;
        }
      }
    }

    if (!headerSent) {
      throw const CorruptedDataException(
        'Encrypted file stream is truncated (incomplete header).',
      );
    }

    if (offset > 0) {
      yield SecretStreamCipherMessage(
        Uint8List.sublistView(buffer, 0, offset),
      );
    }
  }

  SecureKey _derivePasswordKey({
    required String password,
    required Uint8List salt,
    required int opsLimit,
    required int memLimit,
  }) {
    final passwordBytes = password.toCharArray();
    try {
      return _sodium.crypto.pwhash(
        outLen: _sodium.crypto.aeadXChaCha20Poly1305IETF.keyBytes,
        password: passwordBytes,
        salt: salt,
        opsLimit: opsLimit,
        memLimit: memLimit,
        alg: CryptoPwhashAlgorithm.argon2id13,
      );
    } finally {
      passwordBytes.fillRange(0, passwordBytes.length, 0);
    }
  }

  SecureKey _deriveFileSubkey(SecureKey masterKey) =>
      _sodium.crypto.kdf.deriveFromKey(
        masterKey: masterKey,
        context: _fileKdfContext,
        subkeyId: BigInt.one,
        subkeyLen: _sodium.crypto.secretStream.keyBytes,
      );

  SecureKey _deriveMetadataSubkey(SecureKey masterKey) =>
      _sodium.crypto.kdf.deriveFromKey(
        masterKey: masterKey,
        context: _metadataKdfContext,
        subkeyId: BigInt.one,
        subkeyLen: _sodium.crypto.aeadXChaCha20Poly1305IETF.keyBytes,
      );

  EncryptedBlob _wrapKey({
    required SecureKey keyToWrap,
    required SecureKey wrappingKey,
    required Uint8List aad,
  }) {
    final aead = _sodium.crypto.aeadXChaCha20Poly1305IETF;
    final nonce = _sodium.randombytes.buf(aead.nonceBytes);
    final ciphertext = keyToWrap.runUnlockedSync(
      (rawKey) => aead.encrypt(
        message: rawKey,
        nonce: nonce,
        key: wrappingKey,
        additionalData: aad,
      ),
    );
    return EncryptedBlob(
      algorithm: EncryptedBlob.xchacha20Poly1305Algorithm,
      nonce: nonce,
      ciphertext: ciphertext,
    );
  }

  SecureKey _unwrapKey({
    required EncryptedBlob blob,
    required SecureKey wrappingKey,
    required Uint8List aad,
  }) {
    final aead = _sodium.crypto.aeadXChaCha20Poly1305IETF;
    if (blob.nonce.length != aead.nonceBytes ||
        blob.ciphertext.length < aead.aBytes) {
      throw const CorruptedDataException('Corrupted encrypted key blob.');
    }

    final rawKey = aead.decrypt(
      cipherText: blob.ciphertext,
      nonce: blob.nonce,
      key: wrappingKey,
      additionalData: aad,
    );
    try {
      return SecureKey.fromList(_sodium, rawKey);
    } finally {
      rawKey.fillRange(0, rawKey.length, 0);
    }
  }

  (int opsLimit, int memLimit) _resolveArgon2Limits(Argon2Profile profile) {
    final pwhash = _sodium.crypto.pwhash;
    return switch (profile) {
      Argon2Profile.interactive => (
          pwhash.opsLimitInteractive,
          pwhash.memLimitInteractive,
        ),
      Argon2Profile.moderate => (
          pwhash.opsLimitModerate,
          pwhash.memLimitModerate,
        ),
    };
  }

  /// Defensive upper bounds on Argon2id parameters loaded from untrusted
  /// remote `vault.json` files to prevent OOM / CPU freeze DoS attacks.
  static const int maxAllowedOpsLimit = 10;
  static const int maxAllowedMemLimit = 512 * 1024 * 1024; // 512 MiB

  void _validateKdfParams(KdfParams kdf) {
    final pwhash = _sodium.crypto.pwhash;
    if (kdf.salt.length != pwhash.saltBytes) {
      throw CorruptedDataException(
        'Invalid Argon2id salt length: expected ${pwhash.saltBytes}, got ${kdf.salt.length}.',
      );
    }
    if (kdf.opsLimit < pwhash.opsLimitMin ||
        kdf.opsLimit > pwhash.opsLimitMax ||
        kdf.opsLimit > maxAllowedOpsLimit ||
        kdf.memLimit < pwhash.memLimitMin ||
        kdf.memLimit > pwhash.memLimitMax ||
        kdf.memLimit > maxAllowedMemLimit) {
      throw const CorruptedDataException(
        'Argon2id cost parameters are outside safe bounds.',
      );
    }
  }

  String _generateVaultId() {
    final bytes = _sodium.randombytes.buf(16);
    final buffer = StringBuffer();
    for (final byte in bytes) {
      buffer.write(byte.toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }

  Uint8List _masterKeyPasswordAad(String vaultId) =>
      Uint8List.fromList(utf8.encode('zkvdrive:v1:master-key:password:$vaultId'));

  Uint8List _masterKeyRecoveryAad(String vaultId) =>
      Uint8List.fromList(utf8.encode('zkvdrive:v1:master-key:recovery:$vaultId'));

  Uint8List _metadataAad(String? associatedData) => Uint8List.fromList(
        utf8.encode(
          associatedData == null
              ? 'zkvdrive:v1:metadata'
              : 'zkvdrive:v1:metadata:$associatedData',
        ),
      );
}
