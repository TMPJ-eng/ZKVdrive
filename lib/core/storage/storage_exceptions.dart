/// Base exception for all cloud storage errors.
sealed class StorageException implements Exception {
  const StorageException(this.message, [this.cause]);

  final String message;
  final Object? cause;

  @override
  String toString() => '$runtimeType: $message';
}

/// Thrown when authentication fails, tokens expire/are revoked, or the provider
/// is used while disconnected.
final class StorageAuthException extends StorageException {
  const StorageAuthException([
    super.message = 'Cloud storage authentication failed.',
    super.cause,
  ]);
}

/// Thrown when a requested remote file or folder does not exist.
final class StorageNotFoundException extends StorageException {
  const StorageNotFoundException(super.message, [super.cause]);
}

/// Thrown when a conditional write detects that the remote file was modified
/// by another device (ETag / modifiedAt mismatch).
final class StorageConflictException extends StorageException {
  const StorageConflictException(super.message, [super.cause]);
}

/// Thrown on network failures or unexpected HTTP responses from the provider.
final class StorageNetworkException extends StorageException {
  const StorageNetworkException(String message, {this.statusCode, Object? cause})
      : super(message, cause);

  final int? statusCode;

  @override
  String toString() => statusCode != null
      ? '$runtimeType ($statusCode): $message'
      : '$runtimeType: $message';
}
