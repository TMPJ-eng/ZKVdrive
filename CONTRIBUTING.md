# Contributing to ZKVdrive

Thank you for your interest in contributing to **ZKVdrive**! All contributions are licensed under the project's [GNU GPLv3](LICENSE).

---

## Getting Started

1. Fork [TMPJ-eng/ZKVdrive](https://github.com/TMPJ-eng/ZKVdrive) and create a descriptive feature branch (`git checkout -b feat/my-feature`).
2. Install dependencies and verify your local test environment:
   ```bash
   flutter pub get
   flutter analyze
   flutter test -r expanded
   ```
   *(Make sure native `libsodium` is installed on your machine for VM tests: `brew install libsodium` on macOS or `sudo apt-get install libsodium-dev` on Debian/Ubuntu.)*

---

## Architectural Rules

- **Strict separation of concerns:**
  - `lib/core/crypto/` must remain **100% free of Flutter/UI imports** and rely **only** on audited `libsodium` primitives (`sodium_libs`). Never implement cryptographic algorithms by hand.
  - `lib/core/storage/` and `lib/core/vault/` must remain UI-agnostic so they can be unit-tested headlessly.
- **Zero-knowledge & secret hygiene:**
  - Never commit OAuth credentials, `.env` files, `google-services.json`, `GoogleService-Info.plist`, or `client_secret` values.
  - Always zero intermediate key/plaintext buffers (`fillRange(0, length, 0)`) and dispose `SecureKey` instances in `finally` blocks.

---

## Adding a New `CloudStorageProvider`

ZKVdrive is designed to support additional cloud backends (OneDrive, Dropbox, WebDAV / Nextcloud, S3, etc.) without changing the crypto or vault layers.

To add a new provider:

1. **Create a provider directory** under `lib/core/storage/<provider_name>/` (for example `lib/core/storage/webdav/`).
2. **Implement `CloudStorageProvider`** from `lib/core/storage/cloud_storage_provider.dart`:
   - `providerId` & `isConnected`
   - `connect()` & `disconnect()` (prefer client-side OAuth 2.0 + PKCE with minimal scopes and no embedded `client_secret`)
   - `ensureVaultFolder()` (create/locate `ZKVdrive_Vault/` and `ZKVdrive_Vault/blobs/`)
   - `listFiles({String? directoryPath})`
   - `uploadStream(...)` (must stream without buffering multi-GB files in RAM and honor `expectedEtag` by throwing `StorageConflictException` on mismatch)
   - `downloadStream(String remotePath)` (must stream chunks)
   - `deleteFile(String remotePath)`
   - `getFileMetadata(String remotePath)` (return `RemoteFileMetadata` with `etag` and/or `modifiedAt` for multi-device conflict detection)
3. **Export the provider** from `lib/core/storage/storage.dart`.
4. **Write unit tests** in `test/core/storage/<provider_name>_provider_test.dart` using `package:http/testing.dart` (`MockClient`) — no live network calls in CI.
5. **Wire it into the UI** by enabling the provider card in `lib/features/auth/auth_screen.dart`.

---

## Submitting a Pull Request

- Keep commits focused and use [Conventional Commits](https://www.conventionalcommits.org/) (`feat:`, `fix:`, `docs:`, `test:`, `ci:`).
- Ensure `flutter analyze` reports **zero issues** and `flutter test` passes completely before opening your PR.
- For security-sensitive bugs, do **not** open a public PR or issue — follow [SECURITY.md](SECURITY.md) instead.
