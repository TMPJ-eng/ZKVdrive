/// Base exception for vault lifecycle and synchronization errors.
sealed class VaultException implements Exception {
  const VaultException(this.message, [this.cause]);

  final String message;
  final Object? cause;

  @override
  String toString() => '$runtimeType: $message';
}

/// Thrown when an operation requires an unlocked vault.
final class VaultLockedException extends VaultException {
  const VaultLockedException([
    super.message = 'Vault is locked. Unlock it before accessing data.',
  ]);
}

/// Thrown when a vault does not exist on the remote cloud storage.
final class VaultNotInitializedException extends VaultException {
  const VaultNotInitializedException([
    super.message = 'No ZKVdrive vault found on remote storage.',
  ]);
}

/// Thrown when `index.enc` on remote storage was modified by another device
/// since this device last synced (ETag / modifiedAt mismatch).
final class VaultSyncConflictException extends VaultException {
  const VaultSyncConflictException(super.message, [super.cause]);
}

/// Thrown when a requested folder or file entry does not exist in `index.enc`.
final class VaultEntryNotFoundException extends VaultException {
  const VaultEntryNotFoundException(super.message);
}
