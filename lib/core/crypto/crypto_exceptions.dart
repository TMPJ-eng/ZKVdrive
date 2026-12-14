/// Base exception for all cryptographic errors in ZKVdrive.
sealed class CryptoException implements Exception {
  const CryptoException(this.message, [this.cause]);

  final String message;
  final Object? cause;

  @override
  String toString() => '$runtimeType: $message';
}

/// Thrown when the provided master password cannot decrypt the vault master key.
final class InvalidPasswordException extends CryptoException {
  const InvalidPasswordException([
    super.message = 'Invalid master password or corrupted key material.',
    super.cause,
  ]);
}

/// Thrown when the provided recovery key is malformed, fails checksum
/// verification, or cannot decrypt the vault master key.
final class InvalidRecoveryKeyException extends CryptoException {
  const InvalidRecoveryKeyException([
    super.message = 'Invalid recovery key.',
    super.cause,
  ]);
}

/// Thrown when ciphertext, streaming frames, or metadata fail authentication
/// or structural validation (tampering, corruption, or truncation).
final class CorruptedDataException extends CryptoException {
  const CorruptedDataException([
    super.message = 'Data authentication or integrity verification failed.',
    super.cause,
  ]);
}
