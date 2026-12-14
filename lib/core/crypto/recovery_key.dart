import 'dart:typed_data';

import 'package:sodium_libs/sodium_libs_sumo.dart';

import 'crypto_exceptions.dart';

/// Human-readable 256-bit recovery key encoded in Crockford Base32 with a
/// 3-byte BLAKE2b checksum computed via libsodium (`crypto_generichash`).
///
/// Format: 32 key bytes + 3 checksum bytes = 35 bytes = 280 bits = 56 Base32
/// characters grouped as 14 blocks of 4 (`XXXX-XXXX-...-XXXX`).
abstract final class RecoveryKeyCodec {
  static const int keyBytesLength = 32;
  static const int _checksumLength = 3;
  static const int _totalBytes = keyBytesLength + _checksumLength; // 35 bytes
  static const int _encodedCharLength = 56; // 35 * 8 / 5 = 56 chars

  // Crockford Base32 alphabet (excludes I, L, O, U to avoid visual ambiguity).
  static const String _alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

  static final Map<String, int> _decodeMap = _buildDecodeMap();

  static Map<String, int> _buildDecodeMap() {
    final map = <String, int>{};
    for (var i = 0; i < _alphabet.length; i++) {
      map[_alphabet[i]] = i;
    }
    // Crockford typo-tolerant aliases:
    map['O'] = 0;
    map['I'] = 1;
    map['L'] = 1;
    return map;
  }

  /// Generates a new 32-byte random [SecureKey] and its human-readable
  /// formatted recovery string.
  static ({SecureKey key, String formatted}) generate(SodiumSumo sodium) {
    final raw = sodium.randombytes.buf(keyBytesLength);
    try {
      final formatted = _encode(sodium, raw);
      final key = SecureKey.fromList(sodium, raw);
      return (key: key, formatted: formatted);
    } finally {
      raw.fillRange(0, raw.length, 0);
    }
  }

  /// Parses and validates a human-readable recovery key string, returning its
  /// underlying 32-byte [SecureKey].
  ///
  /// Throws [InvalidRecoveryKeyException] if the format or BLAKE2b checksum is
  /// invalid.
  static SecureKey decode(SodiumSumo sodium, String formatted) {
    final normalized = formatted
        .toUpperCase()
        .replaceAll(RegExp(r'[\s\-]+'), '');

    if (normalized.length != _encodedCharLength) {
      throw const InvalidRecoveryKeyException(
        'Recovery key has an invalid length.',
      );
    }

    final bytes = Uint8List(_totalBytes);
    try {
      var bitBuffer = 0;
      var bitsInBuffer = 0;
      var outIndex = 0;

      for (var i = 0; i < normalized.length; i++) {
        final char = normalized[i];
        final value = _decodeMap[char];
        if (value == null) {
          throw InvalidRecoveryKeyException(
            'Recovery key contains invalid character "$char".',
          );
        }

        bitBuffer = (bitBuffer << 5) | value;
        bitsInBuffer += 5;

        if (bitsInBuffer >= 8) {
          bitsInBuffer -= 8;
          bytes[outIndex++] = (bitBuffer >> bitsInBuffer) & 0xFF;
        }
      }

      final keyBytes = bytes.sublist(0, keyBytesLength);
      final providedChecksum = bytes.sublist(keyBytesLength, _totalBytes);
      try {
        final expectedChecksum = _computeChecksum(sodium, keyBytes);
        var diff = 0;
        for (var i = 0; i < _checksumLength; i++) {
          diff |= providedChecksum[i] ^ expectedChecksum[i];
        }
        if (diff != 0) {
          throw const InvalidRecoveryKeyException(
            'Recovery key checksum mismatch (possible typo).',
          );
        }
        return SecureKey.fromList(sodium, keyBytes);
      } finally {
        keyBytes.fillRange(0, keyBytes.length, 0);
      }
    } finally {
      bytes.fillRange(0, bytes.length, 0);
    }
  }

  static String _encode(SodiumSumo sodium, Uint8List keyBytes) {
    final checksum = _computeChecksum(sodium, keyBytes);
    final payload = Uint8List(_totalBytes)
      ..setRange(0, keyBytesLength, keyBytes)
      ..setRange(keyBytesLength, _totalBytes, checksum);

    try {
      final buffer = StringBuffer();
      var bitBuffer = 0;
      var bitsInBuffer = 0;
      var charCount = 0;

      for (final byte in payload) {
        bitBuffer = (bitBuffer << 8) | byte;
        bitsInBuffer += 8;

        while (bitsInBuffer >= 5) {
          bitsInBuffer -= 5;
          final index = (bitBuffer >> bitsInBuffer) & 0x1F;
          if (charCount > 0 && charCount % 4 == 0) {
            buffer.write('-');
          }
          buffer.write(_alphabet[index]);
          charCount++;
        }
      }

      return buffer.toString();
    } finally {
      payload.fillRange(0, payload.length, 0);
    }
  }

  static Uint8List _computeChecksum(SodiumSumo sodium, Uint8List keyBytes) {
    final hash = sodium.crypto.genericHash(
      message: keyBytes,
      outLen: sodium.crypto.genericHash.bytesMin,
    );
    return hash.sublist(0, _checksumLength);
  }
}
