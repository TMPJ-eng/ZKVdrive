import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Low-level key-value backend abstraction for [ConsolidatedSecureStorage],
/// allowing unit tests to run in memory without touching the OS keychain.
abstract interface class RawKeychainBackend {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// Default [RawKeychainBackend] backed by `flutter_secure_storage`.
class FlutterSecureStorageBackend implements RawKeychainBackend {
  FlutterSecureStorageBackend([FlutterSecureStorage? storage])
      : _storage = storage ??
            const FlutterSecureStorage(
              iOptions: IOSOptions(
                accessibility: KeychainAccessibility.unlocked_this_device,
              ),
              mOptions: MacOsOptions(
                accessibility: KeychainAccessibility.unlocked_this_device,
                usesDataProtectionKeychain: false,
              ),
            );

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// Consolidates all ZKVdrive OS-keychain secrets (OAuth tokens, Google client
/// secret, WebDAV passwords, biometric/Chill master keys) into **one single
/// OS Keychain entry** (`zkvdrive_secrets_bundle_v1`).
///
/// Why this matters on macOS:
/// Ad-hoc signed open-source builds get a new code-signature hash (CDHash) on
/// every update. When secrets are stored as separate Login Keychain items,
/// macOS displays a separate "ZKVdrive wants to use your confidential
/// information" permission dialog for *every single item* (easily 6–12 popups
/// in a row after each update). Storing everything in a single Keychain item
/// reduces this to **at most 1 prompt** after an update while keeping all
/// secrets strictly inside the OS Keychain / Keystore (never in plaintext).
///
/// Legacy scattered keys are transparently migrated into the consolidated
/// bundle on first access and deleted from the OS Keychain so future updates
/// never prompt for them again.
class ConsolidatedSecureStorage {
  ConsolidatedSecureStorage({RawKeychainBackend? backend})
      : _backend = backend ?? FlutterSecureStorageBackend();

  /// Shared singleton used by default across the app.
  static final ConsolidatedSecureStorage instance = ConsolidatedSecureStorage();

  static const String bundleKey = 'zkvdrive_secrets_bundle_v1';

  final RawKeychainBackend _backend;

  /// In-memory cache of the decoded bundle for the current session.
  Map<String, String>? _cache;

  /// Set to `true` if reading [bundleKey] from the OS Keychain threw an error
  /// (e.g., user clicked "Deny" on macOS). When `true`, writes stay in memory
  /// for the current session and NEVER overwrite [bundleKey] in the OS
  /// Keychain, preventing accidental erasure of previously stored secrets.
  bool _bundleLoadFailed = false;

  /// Tracks legacy keys already checked during this session so we never hit
  /// the OS Keychain twice for an absent legacy key.
  final Set<String> _checkedLegacyKeys = <String>{};

  /// Serializes all read/write/delete operations so concurrent callers never
  /// overwrite each other's updates to the single JSON bundle.
  Future<void> _queue = Future<void>.value();

  Future<T> _synchronized<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _queue = _queue.then((_) async {
      try {
        completer.complete(await action());
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  Future<Map<String, String>> _loadBundleLocked() async {
    if (_cache != null) return _cache!;
    try {
      final raw = await _backend.read(bundleKey);
      _bundleLoadFailed = false;
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          _cache = decoded.map(
            (k, v) => MapEntry(k, v?.toString() ?? ''),
          )..removeWhere((_, v) => v.isEmpty);
          return _cache!;
        }
      }
    } catch (_) {
      // OS Keychain denied access or threw an I/O error: keep an isolated
      // session-only map and forbid overwriting the persisted bundle.
      _bundleLoadFailed = true;
      _cache = <String, String>{};
      return _cache!;
    }
    _cache = <String, String>{};
    return _cache!;
  }

  Future<void> _saveBundleLocked(Map<String, String> bundle) async {
    _cache = bundle;
    if (_bundleLoadFailed) {
      // Refuse to overwrite the real OS Keychain entry when we couldn't read
      // its existing contents earlier in this session.
      return;
    }
    try {
      if (bundle.isEmpty) {
        await _backend.delete(bundleKey);
      } else {
        await _backend.write(bundleKey, jsonEncode(bundle));
      }
    } catch (_) {
      // Keep the in-memory cache intact for the current session even if the OS
      // keychain rejects the write.
    }
  }

  /// Reads [key] from the consolidated Keychain bundle.
  ///
  /// If [key] is not present in the bundle yet, checks once for a legacy
  /// standalone Keychain entry under the same [key]; if found, migrates it
  /// into the bundle and removes the legacy entry.
  Future<String?> read(String key) {
    return _synchronized(() async {
      final bundle = await _loadBundleLocked();
      final existing = bundle[key];
      if (existing != null && existing.isNotEmpty) {
        return existing;
      }

      if (_checkedLegacyKeys.contains(key)) {
        return null;
      }
      _checkedLegacyKeys.add(key);

      try {
        final legacy = await _backend.read(key);
        if (legacy != null && legacy.isNotEmpty) {
          bundle[key] = legacy;
          await _saveBundleLocked(bundle);
          try {
            await _backend.delete(key);
          } catch (_) {}
          return legacy;
        }
      } catch (_) {}

      return null;
    });
  }

  /// Writes [value] under [key] inside the consolidated Keychain bundle and
  /// removes any leftover legacy standalone entry for [key].
  Future<void> write(String key, String value) {
    return _synchronized(() async {
      final bundle = await _loadBundleLocked();
      bundle[key] = value;
      await _saveBundleLocked(bundle);
      if (!_checkedLegacyKeys.contains(key)) {
        _checkedLegacyKeys.add(key);
        try {
          await _backend.delete(key);
        } catch (_) {}
      }
    });
  }

  /// Deletes [key] from both the consolidated bundle and any legacy entry.
  Future<void> delete(String key) {
    return _synchronized(() async {
      final bundle = await _loadBundleLocked();
      final removed = bundle.remove(key) != null;
      if (removed) {
        await _saveBundleLocked(bundle);
      }
      if (!_checkedLegacyKeys.contains(key)) {
        _checkedLegacyKeys.add(key);
        try {
          await _backend.delete(key);
        } catch (_) {}
      }
    });
  }

  /// Clears the in-memory cache (for example on explicit vault lock).
  void clearMemoryCache() {
    _cache = null;
    _bundleLoadFailed = false;
  }
}
