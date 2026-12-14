# Security Policy — ZKVdrive

This document describes ZKVdrive's zero-knowledge security architecture, cryptographic primitives, threat model, and responsible vulnerability disclosure process for [TMPJ-eng/ZKVdrive](https://github.com/TMPJ-eng/ZKVdrive).

---

## 1. Zero-Knowledge Architecture

ZKVdrive is designed as a **100% zero-knowledge, serverless** client:

- No ZKVdrive server ever receives, stores, or relays your files, encryption keys, metadata, or master password.
- All key derivation, encryption, decryption, and search operations run strictly locally on the user's device.
- The underlying cloud storage provider (Google Drive, etc.) is treated as **untrusted storage**.
- OAuth 2.0 authentication uses **PKCE (`S256`)** exclusively on the client with no embedded `client_secret`, requesting only the minimal `https://www.googleapis.com/auth/drive.file` scope so the app can only see its own `ZKVdrive_Vault/` folder.

---

## 2. Cryptographic Primitives

ZKVdrive does **not** implement custom cryptographic algorithms. All cryptography relies exclusively on audited **`libsodium`** primitives via `sodium_libs`:

| Purpose | Algorithm / Primitive | Design Notes |
| :--- | :--- | :--- |
| **Password Key Derivation (KDF)** | **Argon2id** (`crypto_pwhash_ALG_ARGON2ID13`) | Resistant to GPU/ASIC cracking and side-channel attacks; uses a 16-byte random salt and libsodium recommended `interactive` or `moderate` limits stored in `vault.json`. |
| **Vault Master Key** | 256-bit random `SecureKey` | Generated via `libsodium`, wrapped with the password-derived key and separately wrapped with a 256-bit recovery key using XChaCha20-Poly1305 + context-bound Associated Data (AAD). |
| **Recovery Key** | 256-bit random key + BLAKE2b checksum | Encoded in typo-resistant Crockford Base32 (`XXXX-XXXX-...`) with a 3-byte BLAKE2b (`crypto_generichash`) checksum. |
| **Subkey Derivation** | **BLAKE2b KDF** (`crypto_kdf_derive_from_key`) | Separates file encryption keys (`ZKVFILES`) from metadata encryption keys (`ZKVMETAD`). |
| **Streaming File Encryption** | **`secretstream_xchacha20poly1305`** | Encrypts/decrypts files in **64 KiB chunks** with per-chunk Poly1305 authentication and `TAG_FINAL` truncation detection, keeping RAM usage constant for multi-GB files. |
| **Metadata & Index Encryption** | **XChaCha20-Poly1305** (`aead_xchacha20poly1305_ietf`) | Encrypts `index.enc` (real filenames, folder tree, sizes, MIME types) with fresh random 192-bit nonces and `vaultId`-bound AAD. |
| **Optional Biometric Unlock** | OS Hardware Keychain / Keystore | When enabled, the 32-byte master key is stored exclusively in hardware-backed secure storage (`flutter_secure_storage`, `unlocked_this_device` on Apple platforms) gated by `local_auth`. Never written in plaintext to disk. |

The core cryptographic engine in `lib/core/crypto/` has **zero UI dependencies** to facilitate independent auditing and deterministic unit testing.

---

## 3. Threat Model

### What ZKVdrive Protects Against

- **Cloud provider or cloud account compromise (read access):** An attacker with read access to your Google Drive cannot read file contents, file names, or folder structure without your master password or recovery key.
- **Silent tampering or truncation of remote data:** Any modification, bit flip, or truncation of `vault.json` wrappers, `index.enc`, or `blobs/<uuid>.enc` is detected via Poly1305 authentication tags and `TAG_FINAL` verification.
- **Network eavesdropping:** In addition to HTTPS/TLS with the cloud provider's API, all vault payloads are already end-to-end encrypted on the client.
- **Unattended unlocked device:** Configurable inactivity auto-lock immediately disposes/zeroes the in-memory `SecureKey` and overwrites + deletes ephemeral preview files.

### Out of Scope (Known Limitations)

- **Compromised endpoint:** If the user's OS is compromised by malware (keylogger, memory dumper, rootkit), confidentiality cannot be guaranteed while the vault is unlocked.
- **Weak master password:** Offline brute-force resistance against an exfiltrated `vault.json` depends on the entropy of the user's master password.
- **Inherent cloud metadata:** The cloud provider can still observe total storage volume, number of encrypted blobs, approximate blob sizes, and upload/access timestamps.
- **Malicious remote deletion (availability):** An attacker with write access to the user's cloud account can delete encrypted blobs. Independent backups remain recommended.

---

## 4. Reporting a Vulnerability

If you discover a security vulnerability (cryptography, memory handling, OAuth flow, sync integrity, or binary packaging), please practice responsible disclosure:

1. **Do not open a public GitHub issue** or publish an exploit before a fix is released.
2. Report the vulnerability privately via **GitHub Security Advisories**:  
   👉 [https://github.com/TMPJ-eng/ZKVdrive/security/advisories/new](https://github.com/TMPJ-eng/ZKVdrive/security/advisories/new)
3. Please include as much detail as possible:
   - Clear description of the vulnerability and potential impact;
   - Steps to reproduce or proof of concept;
   - Affected ZKVdrive version, platform, and environment;
   - Suggested remediation, if you have one.

We will acknowledge your report as promptly as possible and coordinate with you to validate, fix, and responsibly disclose the issue.
