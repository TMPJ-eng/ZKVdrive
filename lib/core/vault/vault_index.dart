import '../storage/cloud_storage_provider.dart';

const Object _sentinel = Object();

/// Folder entry stored inside the encrypted `index.enc`.
class VaultFolderEntry {
  const VaultFolderEntry({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.modifiedAt,
    this.parentId,
  });

  final String id;
  final String name;
  final String? parentId;
  final DateTime createdAt;
  final DateTime modifiedAt;

  VaultFolderEntry copyWith({
    String? name,
    Object? parentId = _sentinel,
    DateTime? modifiedAt,
  }) =>
      VaultFolderEntry(
        id: id,
        name: name ?? this.name,
        parentId:
            identical(parentId, _sentinel) ? this.parentId : parentId as String?,
        createdAt: createdAt,
        modifiedAt: modifiedAt ?? this.modifiedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'parentId': parentId,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'modifiedAt': modifiedAt.toUtc().toIso8601String(),
      };

  factory VaultFolderEntry.fromJson(Map<String, dynamic> json) =>
      VaultFolderEntry(
        id: json['id'] as String,
        name: json['name'] as String,
        parentId: json['parentId'] as String?,
        createdAt: DateTime.parse(json['createdAt'] as String).toUtc(),
        modifiedAt: DateTime.parse(json['modifiedAt'] as String).toUtc(),
      );
}

/// File entry stored inside the encrypted `index.enc`, mapping a random remote
/// UUID (`blobs/<uuid>.enc`) to the file's real name, size, MIME type, and dates.
class VaultFileEntry {
  const VaultFileEntry({
    required this.id,
    required this.name,
    required this.size,
    required this.mimeType,
    required this.createdAt,
    required this.modifiedAt,
    this.folderId,
    this.ciphertextSha256,
  });

  /// Random UUID identifying both the index entry and `blobs/<id>.enc`.
  final String id;

  /// Real plaintext filename (only ever stored inside encrypted `index.enc`).
  final String name;

  /// Parent folder ID (`null` for vault root).
  final String? folderId;

  /// Original plaintext size in bytes.
  final int size;

  /// MIME type (e.g. `application/pdf`, `image/jpeg`).
  final String mimeType;

  final DateTime createdAt;
  final DateTime modifiedAt;

  /// Lowercase hex SHA-256 of the encrypted `blobs/<id>.enc` ciphertext, stored
  /// inside AEAD-authenticated `index.enc` to detect blob-swapping attacks.
  final String? ciphertextSha256;

  /// Remote path on the [CloudStorageProvider] (`blobs/<id>.enc`).
  String get blobPath => VaultRemotePaths.blobPath(id);

  VaultFileEntry copyWith({
    String? name,
    Object? folderId = _sentinel,
    int? size,
    String? mimeType,
    DateTime? modifiedAt,
    String? ciphertextSha256,
  }) =>
      VaultFileEntry(
        id: id,
        name: name ?? this.name,
        folderId:
            identical(folderId, _sentinel) ? this.folderId : folderId as String?,
        size: size ?? this.size,
        mimeType: mimeType ?? this.mimeType,
        createdAt: createdAt,
        modifiedAt: modifiedAt ?? this.modifiedAt,
        ciphertextSha256: ciphertextSha256 ?? this.ciphertextSha256,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'folderId': folderId,
        'size': size,
        'mimeType': mimeType,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'modifiedAt': modifiedAt.toUtc().toIso8601String(),
        if (ciphertextSha256 != null) 'ciphertextSha256': ciphertextSha256,
      };

  factory VaultFileEntry.fromJson(Map<String, dynamic> json) => VaultFileEntry(
        id: json['id'] as String,
        name: json['name'] as String,
        folderId: json['folderId'] as String?,
        size: json['size'] as int,
        mimeType: json['mimeType'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String).toUtc(),
        modifiedAt: DateTime.parse(json['modifiedAt'] as String).toUtc(),
        ciphertextSha256: json['ciphertextSha256'] as String?,
      );
}

/// Decrypted in-memory representation of `index.enc`.
class VaultIndex {
  const VaultIndex({
    required this.version,
    required this.revision,
    required this.updatedAt,
    required this.folders,
    required this.files,
  });

  static const int currentVersion = 1;

  factory VaultIndex.empty() => VaultIndex(
        version: currentVersion,
        revision: 1,
        updatedAt: DateTime.now().toUtc(),
        folders: const [],
        files: const [],
      );

  final int version;
  final int revision;
  final DateTime updatedAt;
  final List<VaultFolderEntry> folders;
  final List<VaultFileEntry> files;

  VaultIndex copyWith({
    int? revision,
    DateTime? updatedAt,
    List<VaultFolderEntry>? folders,
    List<VaultFileEntry>? files,
  }) =>
      VaultIndex(
        version: version,
        revision: revision ?? this.revision,
        updatedAt: updatedAt ?? this.updatedAt,
        folders: folders ?? this.folders,
        files: files ?? this.files,
      );

  Map<String, dynamic> toJson() => {
        'version': version,
        'revision': revision,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'folders': folders.map((f) => f.toJson()).toList(),
        'files': files.map((f) => f.toJson()).toList(),
      };

  factory VaultIndex.fromJson(Map<String, dynamic> json) {
    final version = json['version'] as int;
    final revision = json['revision'] as int;
    final updatedAt = DateTime.parse(json['updatedAt'] as String).toUtc();
    final folders = (json['folders'] as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .map(VaultFolderEntry.fromJson)
        .toList();
    final files = (json['files'] as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .map(VaultFileEntry.fromJson)
        .toList();

    return VaultIndex(
      version: version,
      revision: revision,
      updatedAt: updatedAt,
      folders: folders,
      files: files,
    );
  }
}
