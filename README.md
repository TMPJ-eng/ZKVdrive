# ZKVdrive

**Zero-Knowledge Vault Drive** — end-to-end encrypted access to your own cloud storage: 100% zero-knowledge, serverless, and open source.

[![Website](https://img.shields.io/badge/Website-tmpj--eng.github.io%2FZKVdrive-1a56db)](https://tmpj-eng.github.io/ZKVdrive/)
[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-blue.svg)](LICENSE)
[![CI](https://github.com/TMPJ-eng/ZKVdrive/actions/workflows/ci.yml/badge.svg)](https://github.com/TMPJ-eng/ZKVdrive/actions/workflows/ci.yml)
[![Releases](https://img.shields.io/github/v/release/TMPJ-eng/ZKVdrive?include_prereleases&label=Release)](https://github.com/TMPJ-eng/ZKVdrive/releases)

🌐 **Download & Landing Page:** [https://tmpj-eng.github.io/ZKVdrive/](https://tmpj-eng.github.io/ZKVdrive/)

---

## Overview

**ZKVdrive** (**Z**ero-**K**nowledge **V**ault **Drive**) is a cross-platform Flutter application (**macOS, Windows, Linux, iOS, and Android**) that creates and syncs a **100% zero-knowledge encrypted vault** directly on your own cloud storage (**Google Drive**, **WebDAV / Nextcloud**, or local folder, with an extensible `CloudStorageProvider` architecture).

### Core Zero-Knowledge Guarantees

- **No backend servers:** ZKVdrive communicates directly between your device and your cloud provider. There is no ZKVdrive server, no account database, and no telemetry.
- **Client-side encryption only:** Files, file names, folder hierarchy, and metadata are encrypted locally before a single byte leaves your device.
- **Locally derived keys:** Your master password never leaves your device. Keys are derived locally with **Argon2id**, and data is authenticated and encrypted with **XChaCha20-Poly1305** via audited `libsodium` primitives.
- **Minimal OAuth scope:** Google Drive authentication uses client-side **OAuth 2.0 + PKCE** (no embedded `client_secret`) and exclusively requests `https://www.googleapis.com/auth/drive.file`, restricting visibility to ZKVdrive's own `ZKVdrive_Vault/` folder.

---

## Key Features

- **Audited Cryptography (`libsodium`):** Argon2id key derivation (`interactive` & `moderate` profiles), 32-byte random vault master key, XChaCha20-Poly1305 AEAD, and 64 KiB streaming encryption (`secretstream_xchacha20poly1305`) for multi-GB files with constant RAM usage.
- **256-bit Recovery Key:** Generated locally at vault creation in human-readable Crockford Base32 with a BLAKE2b typo-detection checksum.
- **Multi-Device Synchronization:** Checks remote `ETag` / `modifiedAt` on `index.enc` before every write to prevent concurrent devices (e.g., desktop + iPhone) from overwriting each other, plus automatic foreground refresh.
- **Hardware-Backed Biometric Unlock:** Optional Face ID, Touch ID, Android Fingerprint, or Windows Hello storing the master key exclusively in the OS hardware keychain/keystore (`flutter_secure_storage`) — never in plaintext on disk.
- **Inactivity Auto-Lock & Secure Preview:** Configurable inactivity timer that zeroes the in-memory master key and wipes temporary preview files; built-in in-memory viewer for images, text/code, and PDFs.
- **Adaptive Cross-Platform UI:** Persistent sidebar & drag-and-drop on desktop (macOS, Windows, Linux); touch-friendly bottom navigation on mobile (iOS, Android); automatic light/dark theme.

---

## Zero-Knowledge Architecture

```text
+-------------------------------------------------------------------+
|                        Your Device (Client)                       |
|                                                                   |
|  Master Password ---> Argon2id (16 B salt) ---> Wrapping Key      |
|                                                      |            |
|  vault.json <----- XChaCha20-Poly1305 -------- Vault Master Key   |
|  (KDF + wrapped key)                                 |            |
|                              +-----------------------+            |
|                              | (BLAKE2b KDF subkeys)              |
|                              v                                    |
|            +-----------------+------------------+                 |
|            |                                    |                 |
|   Encrypted Index (AEAD)           Streaming Files (64 KiB)       |
|   index.enc                        secretstream_xchacha20poly1305 |
+------------|------------------------------------|-----------------+
             |                                    |
             |   OAuth 2.0 PKCE (drive.file only, |   No ZKVdrive
             |   direct HTTPS to cloud provider)  |   backend server
             v                                    v
+-------------------------------------------------------------------+
|                   Your Google Drive (Untrusted)                   |
|  ZKVdrive_Vault/                                                  |
|  ├── vault.json           # Salt, Argon2id params, wrapped keys   |
|  ├── index.enc            # Encrypted folder tree & UUID mapping  |
|  └── blobs/                                                       |
|      └── <uuid>.enc       # Opaque streaming-encrypted file blobs |
+-------------------------------------------------------------------+
```

### Repository Structure

```text
lib/
├── app/                     # App theme, VaultAppController, biometric & temp cache services
├── core/
│   ├── crypto/              # Zero-knowledge libsodium engine (zero UI dependencies)
│   ├── storage/             # CloudStorageProvider interface & GoogleDriveProvider (PKCE)
│   └── vault/               # VaultManager, encrypted VaultIndex, multi-device sync
└── features/
    ├── auth/                # Cloud provider selection & OAuth sign-in
    ├── onboarding/          # Vault creation (strength meter + recovery key) & unlock
    ├── explorer/            # Adaptive Drive-style file explorer & local search
    ├── viewer/              # Integrated in-memory secure file previewer
    └── settings/            # Biometrics, auto-lock, theme, sync & About/Security
docs/                        # Static GitHub Pages landing & download site
```

---

## Local Build & Development

### Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install) (stable channel, Dart SDK `^3.14`)
- Native `libsodium` installed on your host OS for running VM unit tests:
  - **macOS:** `brew install libsodium`
  - **Linux (Debian/Ubuntu):** `sudo apt-get install libsodium-dev`
- Platform toolchains for your target OS (Xcode for macOS/iOS, Android Studio for Android, Visual Studio C++ for Windows, GTK3/Ninja for Linux).

### Commands

```bash
# Install dependencies
flutter pub get

# Run static analysis
flutter analyze

# Run the full unit & widget test suite
flutter test -r expanded

# Run the app with your Google OAuth Public PKCE Client ID
flutter run --dart-define=GOOGLE_CLIENT_ID=<your-public-client-id>
```

> **Security note:** Never commit local OAuth credentials or secrets (`.env`, `google-services.json`, `GoogleService-Info.plist`, keystores). They are strictly excluded by [.gitignore](.gitignore).

---

## Security & Contributing

- **Security & Threat Model:** Read [SECURITY.md](SECURITY.md) for the full threat model, cryptographic design, and responsible vulnerability disclosure instructions.
- **Contributing:** Interested in fixing a bug or adding a new `CloudStorageProvider` (OneDrive, Dropbox, WebDAV)? See [CONTRIBUTING.md](CONTRIBUTING.md).
- **Releases:** Prebuilt binaries and `SHA256SUMS.txt` checksums are published on [GitHub Releases](https://github.com/TMPJ-eng/ZKVdrive/releases).

---

## License

ZKVdrive is free software licensed under the **GNU General Public License v3.0 (GPLv3)**.  
See [LICENSE](LICENSE) for the full text.
