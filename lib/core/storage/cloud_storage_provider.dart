import 'dart:typed_data';

import 'remote_file_metadata.dart';

/// Standard vault layout constants shared across all [CloudStorageProvider]
/// implementations.
abstract final class VaultRemotePaths {
  /// Dedicated root folder created on the user's cloud storage.
  static const String vaultFolderName = 'ZKVdrive_Vault';

  /// Subfolder storing streaming-encrypted file blobs (`blobs/<uuid>.enc`).
  static const String blobsFolderName = 'blobs';

  /// Public KDF parameters and encrypted master key configuration.
  static const String vaultConfig = 'vault.json';

  /// Encrypted JSON index of folders and file metadata.
  static const String vaultIndex = 'index.enc';

  /// Returns the vault-relative path for an encrypted file blob.
  static String blobPath(String fileId) => '$blobsFolderName/$fileId.enc';
}

/// Abstract contract for cloud storage backends (Google Drive, OneDrive,
/// Dropbox, WebDAV, etc.).
///
/// All paths passed to methods are relative to the dedicated vault folder
/// (`ZKVdrive_Vault/`), e.g. `vault.json`, `index.enc`, `blobs/<uuid>.enc`.
abstract interface class CloudStorageProvider {
  /// Stable identifier for this provider (e.g. `google_drive`, `onedrive`).
  String get providerId;

  /// Whether the provider currently holds a valid authenticated session.
  bool get isConnected;

  /// Authenticates the user with the cloud provider (e.g. OAuth 2.0 + PKCE).
  Future<void> connect();

  /// Ends the session and clears/revokes local credentials.
  Future<void> disconnect();

  /// Ensures `ZKVdrive_Vault/` (and its `blobs/` subfolder) exists on the
  /// remote cloud storage and returns metadata for the vault root folder.
  Future<RemoteFileMetadata> ensureVaultFolder();

  /// Lists files inside the vault root or inside [directoryPath] (e.g. `blobs`).
  Future<List<RemoteFileMetadata>> listFiles({String? directoryPath});

  /// Uploads an encrypted byte stream to [remotePath] (creating or updating
  /// the remote file).
  ///
  /// If [expectedEtag] is provided and does not match the current remote ETag,
  /// throws [StorageConflictException].
  Future<RemoteFileMetadata> uploadStream({
    required String remotePath,
    required Stream<List<int>> dataStream,
    int? contentLength,
    String contentType = 'application/octet-stream',
    String? expectedEtag,
  });

  /// Streams the raw encrypted bytes of [remotePath] without buffering the
  /// entire file in memory.
  Stream<Uint8List> downloadStream(String remotePath);

  /// Permanently deletes the remote file at [remotePath].
  Future<void> deleteFile(String remotePath);

  /// Returns metadata (including ETag / modifiedAt) for [remotePath], or
  /// `null` if the file does not exist.
  Future<RemoteFileMetadata?> getFileMetadata(String remotePath);
}
