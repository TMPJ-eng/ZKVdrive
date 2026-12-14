/// Provider-agnostic metadata describing a remote file or folder inside the
/// ZKVdrive vault.
class RemoteFileMetadata {
  const RemoteFileMetadata({
    required this.id,
    required this.path,
    required this.name,
    required this.size,
    required this.modifiedAt,
    this.etag,
    this.mimeType,
    this.isFolder = false,
  });

  /// Provider-specific unique identifier (e.g. Google Drive file ID).
  final String id;

  /// Vault-relative path (e.g. `vault.json`, `index.enc`, `blobs/<uuid>.enc`).
  final String path;

  /// Basename of the file or folder.
  final String name;

  /// File size in bytes (0 for folders).
  final int size;

  /// Last modification timestamp in UTC.
  final DateTime modifiedAt;

  /// Provider ETag / version / content hash used for optimistic concurrency
  /// checks across devices.
  final String? etag;

  /// Remote MIME type if reported by the provider.
  final String? mimeType;

  /// Whether this entry is a folder.
  final bool isFolder;
}
