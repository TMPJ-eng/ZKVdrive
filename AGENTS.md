# ZKVdrive — Agent & Release Guidelines

## Architecture & Security Rules

- **Zero-knowledge core (`lib/core/crypto/`):** Zero UI dependencies. Use ONLY audited `libsodium` primitives (`sodium_libs`). Never hand-roll cryptographic algorithms.
- **Zero unsolicited network traffic:** Never contact GitHub or any third-party endpoint automatically on app startup or in the background. Update checks must remain 100% manual opt-in.
- **Localization:** All user-facing strings must live in all 8 `.arb` files under `lib/l10n/` (`en`, `fr`, `ar`, `es`, `zh`, `pt`, `de`, `hi`). Always run `flutter gen-l10n` after editing `.arb` files.
- **Verification before commit:** Always run `flutter gen-l10n`, `flutter analyze`, and `flutter test -r expanded` until zero issues and all tests pass.

## Automatic Versioning & Release Workflow

Whenever a new feature or fix is finished and ready to be published:

1. Fetch and read the latest existing Git tag:
   ```bash
   git fetch --tags
   git describe --tags --abbrev=0
   ```
2. Automatically increment the **patch** version (e.g. `v0.1.0` -> `v0.1.1` -> `v0.1.2`; use `v0.1.0` if no tag exists yet).
3. Update `version:` in `pubspec.yaml` to match the new version and increment the build number (e.g. `version: 0.1.1+2`).
4. Commit all changes cleanly on `main` using Conventional Commits.
5. Push `main` to `origin`:
   ```bash
   git push origin main
   ```
6. Create and push the new Git tag to trigger `.github/workflows/release.yml` (which passes `--build-name` from the tag to every platform build and publishes the GitHub Release + `SHA256SUMS.txt`):
   ```bash
   git tag v0.1.1
   git push origin v0.1.1
   ```
