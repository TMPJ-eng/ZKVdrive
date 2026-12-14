import 'dart:async';
import 'dart:ffi' as ffi;
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium_sumo.dart' as sodium_vm;
import 'package:sodium_libs/sodium_libs_sumo.dart';
import 'package:zkvdrive/core/crypto/crypto.dart';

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

/// Collects a byte stream into a single [Uint8List] for small/medium test assertions.
Future<Uint8List> _collectStream(Stream<Uint8List> stream) async {
  final builder = BytesBuilder(copy: false);
  await for (final chunk in stream) {
    builder.add(chunk);
  }
  return builder.takeBytes();
}

/// Re-chunks a [Uint8List] into arbitrary slice sizes to simulate real-world
/// disk/network I/O boundaries.
Stream<Uint8List> _chunkBytes(Uint8List data, int sliceSize) async* {
  for (var offset = 0; offset < data.length; offset += sliceSize) {
    final end = (offset + sliceSize) < data.length
        ? (offset + sliceSize)
        : data.length;
    yield Uint8List.sublistView(data, offset, end);
  }
}

void main() {
  late SodiumSumo sodium;
  late VaultCryptoEngine engine;

  setUpAll(() async {
    sodium = await sodium_vm.SodiumSumoInit.init(_openTestLibsodium);
    engine = VaultCryptoEngine(sodium);
  });

  group('Vault creation & Argon2id key derivation', () {
    test('creates a v1 VaultConfig, serializes to vault.json, and unlocks with password', () {
      const password = 'correct-horse-battery-staple-🔐';
      final created = engine.createVault(
        password,
        profile: Argon2Profile.interactive,
      );

      try {
        expect(created.config.version, equals(1));
        expect(created.config.kdf.algorithm, equals('argon2id13'));
        expect(created.config.kdf.salt.length, equals(16));
        expect(
          created.config.kdf.opsLimit,
          equals(sodium.crypto.pwhash.opsLimitInteractive),
        );
        expect(
          created.config.kdf.memLimit,
          equals(sodium.crypto.pwhash.memLimitInteractive),
        );
        expect(created.masterKey.length, equals(32));

        // Round-trip through JSON (vault.json)
        final jsonStr = created.config.toJsonString(pretty: true);
        final parsedConfig = VaultConfig.fromJsonString(jsonStr);
        expect(parsedConfig.version, equals(1));
        expect(parsedConfig.vaultId, equals(created.config.vaultId));
        expect(parsedConfig.kdf.salt, equals(created.config.kdf.salt));

        // Unlock with correct password
        final unlocked = engine.unlockWithPassword(parsedConfig, password);
        try {
          expect(
            unlocked.extractBytes(),
            equals(created.masterKey.extractBytes()),
          );
        } finally {
          unlocked.dispose();
        }
      } finally {
        created.masterKey.dispose();
      }
    });

    test('supports moderate Argon2id profile as default', () {
      final created = engine.createVault('strong-passphrase-moderate');
      try {
        expect(
          created.config.kdf.opsLimit,
          equals(sodium.crypto.pwhash.opsLimitModerate),
        );
        expect(
          created.config.kdf.memLimit,
          equals(sodium.crypto.pwhash.memLimitModerate),
        );

        final unlocked = engine.unlockWithPassword(
          created.config,
          'strong-passphrase-moderate',
        );
        try {
          expect(
            unlocked.extractBytes(),
            equals(created.masterKey.extractBytes()),
          );
        } finally {
          unlocked.dispose();
        }
      } finally {
        created.masterKey.dispose();
      }
    });

    test('rejects empty master password', () {
      expect(() => engine.createVault(''), throwsArgumentError);
    });

    test('rejects unsupported vault.json schema version', () {
      final created = engine.createVault(
        'pass',
        profile: Argon2Profile.interactive,
      );
      try {
        final badJson = created.config.toJson()..['version'] = 99;
        expect(
          () => VaultConfig.fromJson(badJson),
          throwsA(isA<CorruptedDataException>()),
        );
      } finally {
        created.masterKey.dispose();
      }
    });
  });

  group('Wrong password handling', () {
    test('throws InvalidPasswordException on wrong master password', () {
      final created = engine.createVault(
        'my-secret-password',
        profile: Argon2Profile.interactive,
      );
      try {
        expect(
          () => engine.unlockWithPassword(created.config, 'wrong-password'),
          throwsA(isA<InvalidPasswordException>()),
        );
      } finally {
        created.masterKey.dispose();
      }
    });

    test('detects tampered vaultId via AEAD associated data', () {
      final created = engine.createVault(
        'my-secret-password',
        profile: Argon2Profile.interactive,
      );
      try {
        final tamperedJson = created.config.toJson()
          ..['vaultId'] = '00000000000000000000000000000000';
        final tamperedConfig = VaultConfig.fromJson(tamperedJson);

        expect(
          () => engine.unlockWithPassword(tamperedConfig, 'my-secret-password'),
          throwsA(isA<InvalidPasswordException>()),
        );
      } finally {
        created.masterKey.dispose();
      }
    });
  });

  group('Recovery key', () {
    test('recovers the exact master key and allows password rotation', () {
      final created = engine.createVault(
        'initial-password',
        profile: Argon2Profile.interactive,
      );
      try {
        // Format: 14 groups of 4 Crockford Base32 chars separated by hyphens
        final groups = created.recoveryKey.split('-');
        expect(groups.length, equals(14));
        for (final group in groups) {
          expect(group.length, equals(4));
        }

        // Exact recovery
        final recovered = engine.unlockWithRecoveryKey(
          created.config,
          created.recoveryKey,
        );
        try {
          expect(
            recovered.extractBytes(),
            equals(created.masterKey.extractBytes()),
          );

          // Flexible parsing (lowercase, spaces, no hyphens)
          final flexible = engine.unlockWithRecoveryKey(
            created.config,
            created.recoveryKey.toLowerCase().replaceAll('-', ' '),
          );
          try {
            expect(
              flexible.extractBytes(),
              equals(created.masterKey.extractBytes()),
            );
          } finally {
            flexible.dispose();
          }

          // Rotate master password using recovered key
          final updatedConfig = engine.changeMasterPassword(
            config: created.config,
            masterKey: recovered,
            newPassword: 'brand-new-password',
            profile: Argon2Profile.interactive,
          );

          expect(
            () => engine.unlockWithPassword(updatedConfig, 'initial-password'),
            throwsA(isA<InvalidPasswordException>()),
          );

          final unlockedNew = engine.unlockWithPassword(
            updatedConfig,
            'brand-new-password',
          );
          try {
            expect(
              unlockedNew.extractBytes(),
              equals(created.masterKey.extractBytes()),
            );
          } finally {
            unlockedNew.dispose();
          }
        } finally {
          recovered.dispose();
        }
      } finally {
        created.masterKey.dispose();
      }
    });

    test('rejects recovery key with a single-character typo (BLAKE2b checksum)', () {
      final created = engine.createVault(
        'password',
        profile: Argon2Profile.interactive,
      );
      try {
        final chars = created.recoveryKey.split('');
        chars[0] = chars[0] == '0' ? '1' : '0';
        final typoKey = chars.join();

        expect(
          () => engine.unlockWithRecoveryKey(created.config, typoKey),
          throwsA(isA<InvalidRecoveryKeyException>()),
        );
      } finally {
        created.masterKey.dispose();
      }
    });

    test('rejects a valid recovery key belonging to a different vault', () {
      final vaultA = engine.createVault(
        'pass-a',
        profile: Argon2Profile.interactive,
      );
      final vaultB = engine.createVault(
        'pass-b',
        profile: Argon2Profile.interactive,
      );
      try {
        expect(
          () => engine.unlockWithRecoveryKey(vaultA.config, vaultB.recoveryKey),
          throwsA(isA<InvalidRecoveryKeyException>()),
        );
      } finally {
        vaultA.masterKey.dispose();
        vaultB.masterKey.dispose();
      }
    });
  });

  group('Streaming file encryption (secretstream_xchacha20poly1305)', () {
    late SecureKey masterKey;

    setUp(() {
      masterKey = sodium.crypto.kdf.keygen();
    });

    tearDown(() {
      masterKey.dispose();
    });

    test('encrypts and decrypts empty (0-byte) file', () async {
      final encrypted = await _collectStream(
        engine.encryptStream(const Stream.empty(), masterKey: masterKey),
      );
      // 24-byte header + 17-byte empty final tag frame
      expect(
        encrypted.length,
        equals(
          sodium.crypto.secretStream.headerBytes +
              sodium.crypto.secretStream.aBytes,
        ),
      );

      final decrypted = await _collectStream(
        engine.decryptStream(Stream.value(encrypted), masterKey: masterKey),
      );
      expect(decrypted, isEmpty);
    });

    test('encrypts and decrypts exact multiple of 64 KiB with irregular I/O slices', () async {
      const totalSize = VaultCryptoEngine.fileChunkSize * 3; // 192 KiB
      final plaintext = sodium.randombytes.buf(totalSize);

      final encrypted = await _collectStream(
        engine.encryptStream(
          _chunkBytes(plaintext, 137),
          masterKey: masterKey,
        ),
      );

      final decrypted = await _collectStream(
        engine.decryptStream(
          _chunkBytes(encrypted, 4093),
          masterKey: masterKey,
        ),
      );

      expect(decrypted, equals(plaintext));
    });

    test('streams a large file (16 MiB + 123 B) across 257 chunks without buffering whole file', () async {
      const totalChunks = 256; // 256 * 64 KiB = 16 MiB
      const tailBytes = 123;
      const expectedTotalBytes =
          totalChunks * VaultCryptoEngine.fileChunkSize + tailBytes;

      // Lazy deterministic plaintext generator (zero full-file allocation).
      Stream<Uint8List> generateLargePlaintext() async* {
        for (var chunkIndex = 0; chunkIndex < totalChunks; chunkIndex++) {
          final chunk = Uint8List(VaultCryptoEngine.fileChunkSize);
          final fill = chunkIndex & 0xFF;
          for (var i = 0; i < chunk.length; i++) {
            chunk[i] = (fill + i) & 0xFF;
          }
          yield chunk;
        }
        final tail = Uint8List(tailBytes);
        for (var i = 0; i < tail.length; i++) {
          tail[i] = (0xA5 + i) & 0xFF;
        }
        yield tail;
      }

      // Pipe directly: plaintext -> encryptStream -> decryptStream
      final encryptedStream = engine.encryptStream(
        generateLargePlaintext(),
        masterKey: masterKey,
      );
      final decryptedStream = engine.decryptStream(
        encryptedStream,
        masterKey: masterKey,
      );

      var verifiedBytes = 0;
      await for (final outChunk in decryptedStream) {
        for (var i = 0; i < outChunk.length; i++) {
          final globalIndex = verifiedBytes + i;
          final int expectedByte;
          if (globalIndex < totalChunks * VaultCryptoEngine.fileChunkSize) {
            final chunkIndex = globalIndex ~/ VaultCryptoEngine.fileChunkSize;
            final offsetInChunk = globalIndex % VaultCryptoEngine.fileChunkSize;
            expectedByte = ((chunkIndex & 0xFF) + offsetInChunk) & 0xFF;
          } else {
            final offsetInTail =
                globalIndex - totalChunks * VaultCryptoEngine.fileChunkSize;
            expectedByte = (0xA5 + offsetInTail) & 0xFF;
          }
          if (outChunk[i] != expectedByte) {
            fail(
              'Byte mismatch at offset $globalIndex: '
              'expected $expectedByte, got ${outChunk[i]}',
            );
          }
        }
        verifiedBytes += outChunk.length;
      }

      expect(verifiedBytes, equals(expectedTotalBytes));
    });

    test('detects bit flip in encrypted file content', () async {
      final plaintext = sodium.randombytes.buf(
        VaultCryptoEngine.fileChunkSize * 2 + 500,
      );
      final encrypted = await _collectStream(
        engine.encryptStream(Stream.value(plaintext), masterKey: masterKey),
      );

      // Flip a single bit in the second encrypted chunk
      final corrupted = Uint8List.fromList(encrypted);
      corrupted[VaultCryptoEngine.fileChunkSize + 100] ^= 0x01;

      await expectLater(
        _collectStream(
          engine.decryptStream(Stream.value(corrupted), masterKey: masterKey),
        ),
        throwsA(isA<CorruptedDataException>()),
      );
    });

    test('detects truncated encrypted file stream (missing TAG_FINAL)', () async {
      final plaintext = sodium.randombytes.buf(
        VaultCryptoEngine.fileChunkSize * 2 + 500,
      );
      final encrypted = await _collectStream(
        engine.encryptStream(Stream.value(plaintext), masterKey: masterKey),
      );

      // Keep header + exactly 1 full encrypted chunk, drop the rest
      final truncatedLength = sodium.crypto.secretStream.headerBytes +
          VaultCryptoEngine.fileChunkSize +
          sodium.crypto.secretStream.aBytes;
      final truncated = Uint8List.sublistView(encrypted, 0, truncatedLength);

      await expectLater(
        _collectStream(
          engine.decryptStream(Stream.value(truncated), masterKey: masterKey),
        ),
        throwsA(isA<CorruptedDataException>()),
      );
    });

    test('detects truncated header', () async {
      final tooShort = Uint8List(10);
      await expectLater(
        _collectStream(
          engine.decryptStream(Stream.value(tooShort), masterKey: masterKey),
        ),
        throwsA(isA<CorruptedDataException>()),
      );
    });

    test('rejects decryption with wrong master key', () async {
      final otherKey = sodium.crypto.kdf.keygen();
      try {
        final plaintext = sodium.randombytes.buf(1024);
        final encrypted = await _collectStream(
          engine.encryptStream(Stream.value(plaintext), masterKey: masterKey),
        );

        await expectLater(
          _collectStream(
            engine.decryptStream(Stream.value(encrypted), masterKey: otherKey),
          ),
          throwsA(isA<CorruptedDataException>()),
        );
      } finally {
        otherKey.dispose();
      }
    });
  });

  group('Metadata JSON encryption', () {
    late SecureKey masterKey;

    setUp(() {
      masterKey = sodium.crypto.kdf.keygen();
    });

    tearDown(() {
      masterKey.dispose();
    });

    test('encrypts and decrypts folder/file index JSON with Unicode names', () {
      final index = <String, dynamic>{
        'version': 1,
        'updatedAt': '2026-12-14T16:40:00Z',
        'folders': [
          {'id': 'f1', 'name': 'Documents confidentiels 📁', 'parentId': null},
          {'id': 'f2', 'name': 'Impôts 2026', 'parentId': 'f1'},
        ],
        'files': [
          {
            'id': 'blob_9f3a',
            'name': 'Déclaration_revenus_été.pdf',
            'folderId': 'f2',
            'size': 2457600,
          },
        ],
      };

      final encrypted1 = engine.encryptMetadata(
        index,
        masterKey: masterKey,
        associatedData: 'index.enc',
      );
      final encrypted2 = engine.encryptMetadata(
        index,
        masterKey: masterKey,
        associatedData: 'index.enc',
      );

      // Fresh random nonce guarantees non-deterministic ciphertext
      expect(encrypted1, isNot(equals(encrypted2)));

      final decrypted = engine.decryptMetadata(
        encrypted1,
        masterKey: masterKey,
        associatedData: 'index.enc',
      );
      expect(decrypted, equals(index));
    });

    test('rejects tampered metadata or mismatched associatedData', () {
      final index = <String, dynamic>{'name': 'secret.txt'};
      final encrypted = engine.encryptMetadata(
        index,
        masterKey: masterKey,
        associatedData: 'index.enc',
      );

      // Mismatched AAD
      expect(
        () => engine.decryptMetadata(
          encrypted,
          masterKey: masterKey,
          associatedData: 'other.enc',
        ),
        throwsA(isA<CorruptedDataException>()),
      );

      // Tampered ciphertext byte
      final tampered = Uint8List.fromList(encrypted);
      tampered[tampered.length - 1] ^= 0xFF;
      expect(
        () => engine.decryptMetadata(
          tampered,
          masterKey: masterKey,
          associatedData: 'index.enc',
        ),
        throwsA(isA<CorruptedDataException>()),
      );
    });
  });
}
