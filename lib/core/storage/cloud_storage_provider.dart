/// Abstract contract for cloud storage backends (e.g. Google Drive).
///
/// Concrete implementations live in provider-specific subdirectories under
/// `lib/core/storage/`.
abstract interface class CloudStorageProvider {}
