import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Supported storage provider types for saved vault accounts.
enum AccountProviderType {
  googleDrive,
  localFolder,
}

/// User-chosen convenience vs. maximum-security profile for a vault.
///
/// Both modes keep 100% client-side zero-knowledge encryption (Argon2id +
/// XChaCha20-Poly1305) on Google Drive and local folders.
enum VaultSecurityMode {
  /// Everyday mode: remembers the vault key inside this device's OS keychain so
  /// opening the app goes straight to your files without re-typing your master
  /// password, and disables aggressive inactivity auto-lock.
  chill,

  /// Paranoid / vault-grade mode: never auto-remembers the master key and
  /// enforces strict inactivity auto-lock with full RAM zeroing.
  ultraSecure,
}

/// Metadata for a saved cloud or local vault account.
///
/// Users can configure multiple accounts simultaneously (e.g., two separate
/// Google Drive accounts + a local encrypted SSD vault). No passwords, master
/// keys, or OAuth tokens are ever stored here.
class AccountProfile {
  const AccountProfile({
    required this.id,
    required this.label,
    required this.providerType,
    required this.createdAt,
    this.googleClientId,
    this.googleClientSecret,
    this.localFolderPath,
    this.autoMirrorTargetIds = const [],
    this.securityMode = VaultSecurityMode.chill,
  });

  final String id;
  final String label;
  final AccountProviderType providerType;
  final DateTime createdAt;

  /// Optional custom public OAuth Client ID for Google Drive PKCE.
  final String? googleClientId;

  /// Optional OAuth Client Secret (required by Google for Desktop app OAuth
  /// clients on the token endpoint, even with PKCE).
  final String? googleClientSecret;

  /// Root directory path for [AccountProviderType.localFolder].
  final String? localFolderPath;

  /// Account IDs of secondary vaults that automatically receive an additive
  /// zero-knowledge backup copy (re-encrypted with each target's own master
  /// key) whenever files or folders are added to this vault.
  final List<String> autoMirrorTargetIds;

  /// Security profile for this vault (`chill` vs `ultraSecure`).
  final VaultSecurityMode securityMode;

  AccountProfile copyWith({
    String? label,
    String? googleClientId,
    String? googleClientSecret,
    String? localFolderPath,
    List<String>? autoMirrorTargetIds,
    VaultSecurityMode? securityMode,
  }) =>
      AccountProfile(
        id: id,
        label: label ?? this.label,
        providerType: providerType,
        createdAt: createdAt,
        googleClientId: googleClientId ?? this.googleClientId,
        googleClientSecret: googleClientSecret ?? this.googleClientSecret,
        localFolderPath: localFolderPath ?? this.localFolderPath,
        autoMirrorTargetIds: autoMirrorTargetIds ?? this.autoMirrorTargetIds,
        securityMode: securityMode ?? this.securityMode,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'providerType': providerType.name,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'googleClientId': googleClientId,
        'googleClientSecret': googleClientSecret,
        'localFolderPath': localFolderPath,
        'autoMirrorTargetIds': autoMirrorTargetIds,
        'securityMode': securityMode.name,
      };

  factory AccountProfile.fromJson(Map<String, dynamic> json) {
    final typeName = json['providerType'] as String? ?? 'googleDrive';
    final providerType = AccountProviderType.values.firstWhere(
      (t) => t.name == typeName,
      orElse: () => AccountProviderType.googleDrive,
    );
    final rawTargets = json['autoMirrorTargetIds'];
    final targets = rawTargets is List
        ? rawTargets.whereType<String>().toList()
        : const <String>[];
    final modeName = json['securityMode'] as String?;
    final securityMode = VaultSecurityMode.values.firstWhere(
      (m) => m.name == modeName,
      orElse: () => VaultSecurityMode.chill,
    );
    return AccountProfile(
      id: json['id'] as String,
      label: json['label'] as String,
      providerType: providerType,
      createdAt: DateTime.parse(json['createdAt'] as String).toUtc(),
      googleClientId: json['googleClientId'] as String?,
      googleClientSecret: json['googleClientSecret'] as String?,
      localFolderPath: json['localFolderPath'] as String?,
      autoMirrorTargetIds: targets,
      securityMode: securityMode,
    );
  }
}

/// Persistence contract for saved [AccountProfile] entries and optional global
/// Google OAuth Client ID / Desktop Client Secret.
abstract interface class AccountRegistryStore {
  Future<List<AccountProfile>> readAccounts();
  Future<void> writeAccounts(List<AccountProfile> accounts);
  Future<String?> readSavedGoogleClientId();
  Future<void> writeSavedGoogleClientId(String? clientId);
  Future<String?> readSavedGoogleClientSecret();
  Future<void> writeSavedGoogleClientSecret(String? clientSecret);
}

/// Default [AccountRegistryStore] backed by `shared_preferences`.
class SharedPreferencesAccountRegistryStore implements AccountRegistryStore {
  static const String _accountsKey = 'zkvdrive_accounts_v1';
  static const String _googleClientIdKey = 'zkvdrive_google_client_id';
  static const String _googleClientSecretKey = 'zkvdrive_google_client_secret';

  @override
  Future<List<AccountProfile>> readAccounts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_accountsKey);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .cast<Map<String, dynamic>>()
          .map(AccountProfile.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> writeAccounts(List<AccountProfile> accounts) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(accounts.map((a) => a.toJson()).toList());
      await prefs.setString(_accountsKey, encoded);
    } catch (_) {}
  }

  @override
  Future<String?> readSavedGoogleClientId() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_googleClientIdKey);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> writeSavedGoogleClientId(String? clientId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (clientId == null || clientId.trim().isEmpty) {
        await prefs.remove(_googleClientIdKey);
      } else {
        await prefs.setString(_googleClientIdKey, clientId.trim());
      }
    } catch (_) {}
  }

  @override
  Future<String?> readSavedGoogleClientSecret() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_googleClientSecretKey);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> writeSavedGoogleClientSecret(String? clientSecret) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (clientSecret == null || clientSecret.trim().isEmpty) {
        await prefs.remove(_googleClientSecretKey);
      } else {
        await prefs.setString(_googleClientSecretKey, clientSecret.trim());
      }
    } catch (_) {}
  }
}

/// In-memory [AccountRegistryStore] for unit & widget tests.
class InMemoryAccountRegistryStore implements AccountRegistryStore {
  List<AccountProfile> _accounts = const [];
  String? _googleClientId;
  String? _googleClientSecret;

  @override
  Future<List<AccountProfile>> readAccounts() async => List.of(_accounts);

  @override
  Future<void> writeAccounts(List<AccountProfile> accounts) async {
    _accounts = List.of(accounts);
  }

  @override
  Future<String?> readSavedGoogleClientId() async => _googleClientId;

  @override
  Future<void> writeSavedGoogleClientId(String? clientId) async {
    _googleClientId = clientId;
  }

  @override
  Future<String?> readSavedGoogleClientSecret() async => _googleClientSecret;

  @override
  Future<void> writeSavedGoogleClientSecret(String? clientSecret) async {
    _googleClientSecret = clientSecret;
  }
}
