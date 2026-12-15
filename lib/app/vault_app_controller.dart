import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sodium_libs/sodium_libs_sumo.dart';

import '../core/crypto/crypto.dart';
import '../core/storage/storage.dart';
import '../core/vault/vault.dart';
import 'account_profile.dart';
import 'biometric_vault_service.dart';
import 'consolidated_secure_storage.dart';
import 'locale_preferences.dart';
import 'secure_temp_cache.dart';

/// In-memory [VaultRevisionStore] for unit and widget tests.
class InMemoryVaultRevisionStore implements VaultRevisionStore {
  final Map<String, int> _revisions = <String, int>{};

  @override
  Future<int> readHighestRevision(String vaultId) async =>
      _revisions[vaultId] ?? 0;

  @override
  Future<void> writeHighestRevision(String vaultId, int revision) async {
    final existing = _revisions[vaultId] ?? 0;
    if (revision > existing) {
      _revisions[vaultId] = revision;
    }
  }
}

/// Persists the highest seen `index.enc` revision per `vaultId` in
/// `SharedPreferences` so rollback attacks are detected even across restarts.
class SharedPreferencesVaultRevisionStore implements VaultRevisionStore {
  static String _key(String vaultId) => 'zkvdrive_rev_watermark_$vaultId';

  @override
  Future<int> readHighestRevision(String vaultId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt(_key(vaultId)) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  @override
  Future<void> writeHighestRevision(String vaultId, int revision) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final existing = prefs.getInt(_key(vaultId)) ?? 0;
      if (revision > existing) {
        await prefs.setInt(_key(vaultId), revision);
      }
    } catch (_) {}
  }
}

/// Known localized error keys emitted by [VaultAppController].
enum VaultUiErrorCode {
  invalidPassword,
  invalidRecoveryKey,
  biometricCancelled,
}

/// High-level navigation stage of the ZKVdrive application.
enum AppStage {
  /// User has not connected a cloud provider yet.
  auth,

  /// Cloud connected; checking whether `vault.json` exists remotely.
  checkingVault,

  /// No `vault.json` found — create master password & confirm recovery key.
  createVault,

  /// `vault.json` exists — enter master password, recovery key, or biometrics.
  unlockVault,

  /// Vault unlocked — full adaptive file explorer.
  unlocked,
}

/// Summary returned after mirroring a folder or file to one or more other
/// unlocked vaults (e.g. Drive 1 -> Drive 2 + Local SSD).
class MultiVaultSyncSummary {
  const MultiVaultSyncSummary({
    required this.copiedFiles,
    required this.skippedFiles,
    required this.targetVaultCount,
    this.errors = const [],
  });

  final int copiedFiles;
  final int skippedFiles;
  final int targetVaultCount;
  final List<String> errors;
}

/// Active streaming transfer progress (encryption + upload, or download + decryption).
class TransferProgress {
  const TransferProgress({
    required this.fileName,
    required this.isUpload,
    required this.bytesProcessed,
    required this.totalBytes,
    this.batchLabel,
    this.batchCompletedFiles,
    this.batchTotalFiles,
    this.batchBytesProcessed,
    this.batchTotalBytes,
    this.targetAccountId,
    this.targetFolderId,
    this.statusDetail,
    this.bytesPerSecond,
    this.estimatedRemaining,
    this.isIndeterminate = false,
  });

  final String fileName;
  final bool isUpload;
  final int bytesProcessed;
  final int totalBytes;

  /// Optional folder-level batch progress when uploading or resuming a folder.
  final String? batchLabel;
  final int? batchCompletedFiles;
  final int? batchTotalFiles;
  final int? batchBytesProcessed;
  final int? batchTotalBytes;
  final String? targetAccountId;
  final String? targetFolderId;

  /// Optional human-readable phase description (e.g. "Analyse du dossier...",
  /// "Création de l'arborescence : 12/45 dossiers...").
  final String? statusDetail;

  /// Instantaneous/average transfer throughput in bytes per second.
  final double? bytesPerSecond;

  /// Estimated time remaining for the active file or folder batch.
  final Duration? estimatedRemaining;

  /// True while scanning a folder before total bytes are known.
  final bool isIndeterminate;

  bool get isBatch => batchTotalFiles != null && batchTotalFiles! > 0;

  double get fraction =>
      totalBytes <= 0 ? 0.0 : (bytesProcessed / totalBytes).clamp(0.0, 1.0);

  double get batchFraction {
    if (!isBatch) return fraction;
    if (batchTotalBytes != null && batchTotalBytes! > 0) {
      return ((batchBytesProcessed ?? 0) / batchTotalBytes!).clamp(0.0, 1.0);
    }
    return ((batchCompletedFiles ?? 0) / batchTotalFiles!).clamp(0.0, 1.0);
  }
}

class _FolderBatchState {
  _FolderBatchState({
    required this.label,
    required this.totalFiles,
    required this.totalBytes,
    required this.accountId,
    required this.rootFolderId,
  }) : startedAt = DateTime.now();

  final String label;
  final int totalFiles;
  final int totalBytes;
  final String? accountId;
  String? rootFolderId;
  DateTime startedAt;
  int completedFiles = 0;
  int completedBytes = 0;
  int _nextToken = 0;
  final Map<int, int> inFlightBytes = <int, int>{};

  int allocateToken() => _nextToken++;

  int get totalBytesProcessed {
    var sum = completedBytes;
    for (final v in inFlightBytes.values) {
      sum += v;
    }
    return sum;
  }

  ({double? bytesPerSecond, Duration? eta}) computeRateAndEta() {
    final elapsedMs = DateTime.now().difference(startedAt).inMilliseconds;
    final processed = totalBytesProcessed;
    if (elapsedMs < 400 || processed <= 0) {
      return (bytesPerSecond: null, eta: null);
    }
    final bps = processed / (elapsedMs / 1000.0);
    final remainingBytes = totalBytes - processed;
    if (bps <= 1 || remainingBytes <= 0) {
      return (bytesPerSecond: bps, eta: Duration.zero);
    }
    return (
      bytesPerSecond: bps,
      eta: Duration(seconds: (remainingBytes / bps).ceil()),
    );
  }
}

/// Central application state controller coordinating [CloudStorageProvider],
/// [VaultCryptoEngine], [VaultManager], [BiometricVaultService],
/// [SecureTempCache], inactivity auto-lock, and foreground auto-sync.
class VaultAppController extends ChangeNotifier {
  VaultAppController({
    required this._sodium,
    required this._crypto,
    CloudStorageProvider? initialStorage,
    SecureTempCache? tempCache,
    BiometricVaultService? biometricService,
    LocalePreferenceStore? localeStore,
    AccountRegistryStore? accountStore,
    VaultRevisionStore? revisionStore,
    Duration? autoLockDuration = const Duration(minutes: 5),
  })  : _storage = initialStorage,
        tempCache = tempCache ?? SecureTempCache(),
        biometricService = biometricService ?? BiometricVaultService(),
        _localeStore = localeStore ?? SharedPreferencesLocaleStore(),
        _accountStore = accountStore ?? SharedPreferencesAccountRegistryStore(),
        _revisionStore = revisionStore ?? SharedPreferencesVaultRevisionStore(),
        // ignore: prefer_initializing_formals
        _autoLockDuration = autoLockDuration;

  final SodiumSumo _sodium;
  final VaultCryptoEngine _crypto;
  final SecureTempCache tempCache;
  final BiometricVaultService biometricService;
  final LocalePreferenceStore _localeStore;
  final AccountRegistryStore _accountStore;
  final VaultRevisionStore _revisionStore;

  CloudStorageProvider? _storage;
  VaultManager? _vaultManager;

  AppStage _stage = AppStage.auth;
  ThemeMode _themeMode = ThemeMode.system;
  Locale? _locale;
  List<AccountProfile> _accounts = const [];
  AccountProfile? _activeAccount;
  VaultSecurityMode _securityMode = VaultSecurityMode.ultraSecure;
  String? _savedGoogleClientId;
  String? _savedGoogleClientSecret;
  final Map<String, _UnlockedVaultSession> _unlockedSessions = {};
  static const String _uploadChunkSizePrefKey = 'zkvdrive_upload_chunk_size_bytes';
  static const String _parallelUploadsPrefKey = 'zkvdrive_parallel_uploads';

  VaultConflictStrategy _conflictStrategy = VaultConflictStrategy.pullAndMerge;
  int _uploadChunkSizeBytes = GoogleDriveProvider.defaultResumableChunkSize;
  int _parallelUploads = 4;
  Duration? _autoLockDuration;
  DateTime? _lastActivityAt;
  Timer? _inactivityTimer;
  Timer? _clipboardClearTimer;

  /// Schedules automatic erasure of a copied sensitive string (such as a vault
  /// recovery key) from the OS clipboard after [delay]. Lives on the app
  /// controller so navigating away from [CreateVaultScreen] does NOT cancel it.
  /// Only clears the clipboard if it still contains [expectedText].
  void scheduleRecoveryClipboardClear(
    String expectedText, {
    Duration delay = const Duration(seconds: 60),
  }) {
    _clipboardClearTimer?.cancel();
    _clipboardClearTimer = Timer(delay, () async {
      try {
        final current = await Clipboard.getData(Clipboard.kTextPlain);
        if (current?.text == expectedText) {
          await Clipboard.setData(const ClipboardData(text: ''));
        }
      } catch (_) {}
    });
  }
  DateTime? _lastSyncedAt;

  bool _isBusy = false;
  bool _biometricSupported = false;
  bool _biometricEnabled = false;
  String? _remoteVaultId;
  VaultUiErrorCode? _errorCode;
  String? _errorMessage;
  String? _pendingRecoveryKey;
  TransferProgress? _activeTransfer;
  _FolderBatchState? _folderBatch;

  AppStage get stage => _stage;
  ThemeMode get themeMode => _themeMode;
  Locale? get locale => _locale;
  List<AccountProfile> get accounts => List.unmodifiable(_accounts);
  AccountProfile? get activeAccount => _activeAccount;
  String? get savedGoogleClientId => _savedGoogleClientId;
  String? get savedGoogleClientSecret => _savedGoogleClientSecret;
  int get unlockedSessionCount => _unlockedSessions.length;

  /// Returns `true` when [accountId] is already unlocked in RAM for the current
  /// session and can be switched to instantaneously without re-entering its
  /// master password.
  bool isAccountUnlockedInSession(String accountId) {
    final session = _unlockedSessions[accountId];
    return session != null && session.vaultManager.isUnlocked;
  }

  /// Instantly switches to [account] if it is already unlocked in RAM during
  /// the current session (zero password re-entry, zero network wait).
  ///
  /// Returns `true` if the instant switch succeeded, or `false` if [account]
  /// has not been unlocked yet in this session.
  bool trySwitchToUnlockedAccount(AccountProfile account) {
    final session = _unlockedSessions[account.id];
    if (session == null || !session.vaultManager.isUnlocked) {
      return false;
    }

    _saveCurrentSessionIfUnlocked();

    _activeAccount = account;
    _securityMode = account.securityMode;
    if (_securityMode == VaultSecurityMode.chill &&
        !_hasAnyUltraSecureUnlockedSession()) {
      _autoLockDuration = null;
      _cancelInactivityTimer();
    } else {
      _autoLockDuration ??= const Duration(minutes: 5);
    }
    _storage = session.storage;
    _vaultManager = session.vaultManager;
    _remoteVaultId = session.remoteVaultId;
    _lastSyncedAt = session.lastSyncedAt;
    _pendingRecoveryKey = null;
    _errorMessage = null;
    _errorCode = null;
    _enterUnlockedStage();
    _refreshBiometricState(_remoteVaultId).then((_) => notifyListeners());
    return true;
  }

  VaultManager? _resolveManagerForAccount(String? accountId) {
    if (accountId != null) {
      final session = _unlockedSessions[accountId];
      if (session != null && session.vaultManager.isUnlocked) {
        return session.vaultManager;
      }
      if (_activeAccount?.id == accountId) {
        return _vaultManager;
      }
      return null;
    }
    return _vaultManager;
  }

  AccountProfile? _profileForAccount(String? accountId) {
    if (accountId == null) return _activeAccount;
    return _accounts.cast<AccountProfile?>().firstWhere(
          (a) => a?.id == accountId,
          orElse: () => _activeAccount?.id == accountId ? _activeAccount : null,
        );
  }

  void _saveCurrentSessionIfUnlocked() {
    final acc = _activeAccount;
    final storage = _storage;
    final manager = _vaultManager;
    if (acc != null && storage != null && manager != null && manager.isUnlocked) {
      _unlockedSessions[acc.id] = _UnlockedVaultSession(
        account: acc,
        storage: storage,
        vaultManager: manager,
        remoteVaultId: _remoteVaultId,
        lastSyncedAt: _lastSyncedAt,
      );
    }
  }

  bool _hasAnyUltraSecureUnlockedSession() {
    if (_activeAccount?.securityMode == VaultSecurityMode.ultraSecure &&
        _vaultManager != null &&
        _vaultManager!.isUnlocked) {
      return true;
    }
    for (final session in _unlockedSessions.values) {
      if (session.vaultManager.isUnlocked &&
          session.account.securityMode == VaultSecurityMode.ultraSecure) {
        return true;
      }
    }
    return false;
  }

  void _lockAllCachedSessions() {
    for (final session in _unlockedSessions.values) {
      session.vaultManager.lock();
    }
    _unlockedSessions.clear();
    ConsolidatedSecureStorage.instance.clearMemoryCache();
  }
  VaultConflictStrategy get conflictStrategy => _conflictStrategy;
  int get uploadChunkSizeBytes => _uploadChunkSizeBytes;
  int get parallelUploads => _parallelUploads;
  Duration? get autoLockDuration => _autoLockDuration;
  DateTime? get lastSyncedAt => _lastSyncedAt;
  bool get isBusy => _isBusy;
  bool get biometricSupported => _biometricSupported;
  bool get biometricEnabled => _biometricEnabled;
  VaultUiErrorCode? get errorCode => _errorCode;
  String? get errorMessage => _errorMessage;
  String? get pendingRecoveryKey => _pendingRecoveryKey;
  TransferProgress? get activeTransfer => _activeTransfer;
  CloudStorageProvider? get storage => _storage;
  VaultManager? get vaultManager => _vaultManager;
  VaultIndex? get currentIndex =>
      (_vaultManager != null && _vaultManager!.isUnlocked)
          ? _vaultManager!.currentIndex
          : null;

  @override
  void dispose() {
    _cancelInactivityTimer();
    _clipboardClearTimer?.cancel();
    _clipboardClearTimer = null;
    _lockAllCachedSessions();
    _vaultManager?.lock();
    super.dispose();
  }

  void setThemeMode(ThemeMode mode) {
    _themeMode = mode;
    notifyListeners();
  }

  /// Updates the resumable upload RAM buffer / chunk size (8 MiB to 2 GiB,
  /// normalized to a multiple of 256 KiB) and persists it locally.
  Future<void> setUploadChunkSizeBytes(int bytes) async {
    final normalized = GoogleDriveProvider.normalizeChunkSize(bytes);
    _uploadChunkSizeBytes = normalized;
    GoogleDriveProvider.globalResumableChunkSize = normalized;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_uploadChunkSizePrefKey, normalized);
    } catch (_) {}
  }

  /// Updates the number of concurrent parallel file uploads (1 to 32) and
  /// persists it locally.
  Future<void> setParallelUploads(int count) async {
    final clamped = count.clamp(1, 32);
    _parallelUploads = clamped;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_parallelUploadsPrefKey, clamped);
    } catch (_) {}
  }

  /// Loads saved locale, multi-account list, and optional saved Google Client ID.
  Future<void> loadSavedPreferences() async {
    await loadSavedLocale();
    _accounts = await _accountStore.readAccounts();
    _savedGoogleClientId = await _accountStore.readSavedGoogleClientId();
    _savedGoogleClientSecret =
        await _accountStore.readSavedGoogleClientSecret();
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedChunk = prefs.getInt(_uploadChunkSizePrefKey);
      if (savedChunk != null && savedChunk >= GoogleDriveProvider.chunkQuantumBytes) {
        _uploadChunkSizeBytes = GoogleDriveProvider.normalizeChunkSize(savedChunk);
        GoogleDriveProvider.globalResumableChunkSize = _uploadChunkSizeBytes;
      }
      final savedParallel = prefs.getInt(_parallelUploadsPrefKey);
      if (savedParallel != null && savedParallel >= 1) {
        _parallelUploads = savedParallel.clamp(1, 32);
      }
    } catch (_) {}
    notifyListeners();
  }

  /// Loads any previously saved user locale from [LocalePreferenceStore].
  Future<void> loadSavedLocale() async {
    final code = await _localeStore.readLanguageCode();
    if (code != null && kSupportedLanguages.any((l) => l.code == code)) {
      _locale = Locale(code);
      notifyListeners();
    }
  }

  /// Saves a default Google OAuth PKCE Client ID (and optional Desktop Client
  /// Secret) so users only enter them once (even when connecting 2+ accounts).
  Future<void> saveDefaultGoogleClientId(
    String? clientId, {
    String? clientSecret,
  }) async {
    final trimmed = clientId?.trim();
    _savedGoogleClientId = (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    await _accountStore.writeSavedGoogleClientId(_savedGoogleClientId);
    if (clientSecret != null) {
      final trimmedSecret = clientSecret.trim();
      _savedGoogleClientSecret =
          trimmedSecret.isEmpty ? null : trimmedSecret;
      await _accountStore
          .writeSavedGoogleClientSecret(_savedGoogleClientSecret);
    }
    notifyListeners();
  }

  /// Registers a new Google Drive account profile (supports unlimited accounts).
  Future<AccountProfile> addGoogleDriveAccount({
    required String label,
    String? clientId,
    String? clientSecret,
  }) async {
    final profile = AccountProfile(
      id: 'gd_${DateTime.now().microsecondsSinceEpoch}',
      label: label.trim().isEmpty
          ? 'Google Drive ${_accounts.where((a) => a.providerType == AccountProviderType.googleDrive).length + 1}'
          : label.trim(),
      providerType: AccountProviderType.googleDrive,
      createdAt: DateTime.now().toUtc(),
      googleClientId: clientId?.trim(),
      googleClientSecret: clientSecret?.trim(),
    );
    _accounts = [..._accounts, profile];
    await _accountStore.writeAccounts(_accounts);
    notifyListeners();
    return profile;
  }

  /// Registers a new local encrypted folder vault profile.
  Future<AccountProfile> addLocalFolderAccount({
    required String label,
    required String folderPath,
  }) async {
    final profile = AccountProfile(
      id: 'local_${DateTime.now().microsecondsSinceEpoch}',
      label: label.trim().isEmpty ? 'Local Vault' : label.trim(),
      providerType: AccountProviderType.localFolder,
      createdAt: DateTime.now().toUtc(),
      localFolderPath: folderPath,
    );
    _accounts = [..._accounts, profile];
    await _accountStore.writeAccounts(_accounts);
    notifyListeners();
    return profile;
  }

  /// Registers a new WebDAV / Nextcloud account profile.
  ///
  /// The WebDAV password is stored strictly in OS secure storage, never in
  /// `SharedPreferences`.
  Future<AccountProfile> addWebDavAccount({
    required String label,
    required String url,
    required String username,
    required String password,
  }) async {
    final id = 'webdav_${DateTime.now().microsecondsSinceEpoch}';
    final profile = AccountProfile(
      id: id,
      label: label.trim().isEmpty ? 'WebDAV / Nextcloud' : label.trim(),
      providerType: AccountProviderType.webDav,
      createdAt: DateTime.now().toUtc(),
      webDavUrl: url.trim(),
      webDavUsername: username.trim(),
    );
    await _accountStore.writeWebDavPassword(id, password);
    _accounts = [..._accounts, profile];
    await _accountStore.writeAccounts(_accounts);
    notifyListeners();
    return profile;
  }

  /// Reads the securely stored WebDAV password for [accountId].
  Future<String?> readWebDavPassword(String accountId) =>
      _accountStore.readWebDavPassword(accountId);

  /// Secondary vault IDs configured to automatically receive additive
  /// zero-knowledge backup copies whenever files/folders are added to the
  /// currently active vault.
  List<String> get activeAutoMirrorTargets =>
      _activeAccount?.autoMirrorTargetIds ?? const [];
  VaultSecurityMode get securityMode => _securityMode;

  /// Switches the active vault between **Chill mode** (remembers the vault key
  /// in this device's OS keychain so opening the app goes straight to your
  /// files without re-typing your master password, and disables aggressive
  /// inactivity auto-lock) and **Ultra-Secure mode** (forgets any remembered
  /// key immediately and enforces strict inactivity auto-lock).
  Future<void> setSecurityMode(VaultSecurityMode mode) async {
    _securityMode = mode;

    final active = _activeAccount;
    if (active != null) {
      final updated = active.copyWith(securityMode: mode);
      _activeAccount = updated;
      _accounts =
          _accounts.map((a) => a.id == active.id ? updated : a).toList();
      final cached = _unlockedSessions[active.id];
      if (cached != null) {
        _unlockedSessions[active.id] = _UnlockedVaultSession(
          account: updated,
          storage: cached.storage,
          vaultManager: cached.vaultManager,
          remoteVaultId: cached.remoteVaultId,
          lastSyncedAt: cached.lastSyncedAt,
        );
      }
      await _accountStore.writeAccounts(_accounts);
    }

    final vaultId = _vaultManager?.config?.vaultId ?? _remoteVaultId;
    if (mode == VaultSecurityMode.chill) {
      _autoLockDuration = null;
      _cancelInactivityTimer();
      await _persistChillModeKeyIfEnabled();
    } else {
      if (vaultId != null) {
        await biometricService.clearChillModeKey(vaultId);
      }
      _autoLockDuration ??= const Duration(minutes: 5);
      if (_stage == AppStage.unlocked) {
        _resetInactivityTimer();
      }
    }
    notifyListeners();
  }

  Future<void> _persistChillModeKeyIfEnabled() async {
    if (_securityMode != VaultSecurityMode.chill) return;
    final manager = _vaultManager;
    final vaultId = manager?.config?.vaultId ?? _remoteVaultId;
    if (manager == null || vaultId == null || !manager.isUnlocked) return;

    final rawCopy = manager.runWithMasterKeyUnlocked(
      (bytes) => Uint8List.fromList(bytes),
    );
    try {
      await biometricService.saveChillModeKey(
        vaultId: vaultId,
        rawMasterKey: rawCopy,
      );
    } finally {
      rawCopy.fillRange(0, rawCopy.length, 0);
    }
  }

  /// Persists the list of secondary vault IDs that automatically mirror new
  /// folders and files added to [sourceAccountId].
  Future<void> setAutoMirrorTargets(
    String sourceAccountId,
    List<String> targetAccountIds,
  ) async {
    final cleaned = targetAccountIds
        .where((id) => id != sourceAccountId)
        .toSet()
        .toList();

    _accounts = _accounts.map((a) {
      if (a.id != sourceAccountId) return a;
      return a.copyWith(autoMirrorTargetIds: cleaned);
    }).toList();

    if (_activeAccount?.id == sourceAccountId) {
      _activeAccount = _activeAccount!.copyWith(autoMirrorTargetIds: cleaned);
      final cached = _unlockedSessions[sourceAccountId];
      if (cached != null) {
        _unlockedSessions[sourceAccountId] = _UnlockedVaultSession(
          account: _activeAccount!,
          storage: cached.storage,
          vaultManager: cached.vaultManager,
          remoteVaultId: cached.remoteVaultId,
          lastSyncedAt: cached.lastSyncedAt,
        );
      }
    }

    await _accountStore.writeAccounts(_accounts);
    notifyListeners();
  }

  /// Removes a saved account profile from the registry.
  Future<void> removeAccount(String accountId) async {
    final cached = _unlockedSessions.remove(accountId);
    cached?.vaultManager.lock();
    await _accountStore.writeWebDavPassword(accountId, null);
    if (_activeAccount?.id == accountId) {
      await disconnectCloud();
    }
    _accounts = _accounts
        .where((a) => a.id != accountId)
        .map(
          (a) => a.autoMirrorTargetIds.contains(accountId)
              ? a.copyWith(
                  autoMirrorTargetIds: a.autoMirrorTargetIds
                      .where((id) => id != accountId)
                      .toList(),
                )
              : a,
        )
        .toList();
    await _accountStore.writeAccounts(_accounts);
    notifyListeners();
  }

  /// Returns to the multi-account home screen so the user can pick or add
  /// another vault, while keeping already-unlocked vaults cached in RAM until
  /// the user explicitly locks the app or the inactivity timer fires.
  Future<void> switchAccount() async {
    _saveCurrentSessionIfUnlocked();
    _pendingRecoveryKey = null;
    _errorMessage = null;
    _errorCode = null;
    _stage = AppStage.auth;
    if (_unlockedSessions.isNotEmpty) {
      _lastActivityAt = DateTime.now().toUtc();
      _resetInactivityTimer();
    }
    notifyListeners();
  }

  /// Sets and persists the application locale (`null` uses system language with
  /// English fallback).
  Future<void> setLocale(Locale? locale) async {
    _locale = locale;
    notifyListeners();
    await _localeStore.writeLanguageCode(locale?.languageCode);
  }

  void setConflictStrategy(VaultConflictStrategy strategy) {
    _conflictStrategy = strategy;
    notifyListeners();
  }

  /// Configures the inactivity auto-lock duration (`null` disables auto-lock).
  void setAutoLockDuration(Duration? duration) {
    _autoLockDuration = duration;
    if (_stage == AppStage.unlocked) {
      _resetInactivityTimer();
    }
    notifyListeners();
  }

  /// Records user interaction and resets the inactivity auto-lock timer.
  void recordUserActivity() {
    if (_stage != AppStage.unlocked) return;
    _lastActivityAt = DateTime.now().toUtc();
    _resetInactivityTimer();
  }

  /// Called when the application returns to the foreground (`AppLifecycleState.resumed`).
  ///
  /// - If the inactivity timeout elapsed while backgrounded, immediately locks
  ///   the vault and purges memory + temp cache.
  /// - Otherwise, automatically refreshes `index.enc` from remote storage so
  ///   files added on another device appear immediately.
  Future<void> handleAppResumed() async {
    if (_stage != AppStage.unlocked) return;

    final timeout = _autoLockDuration;
    final last = _lastActivityAt;
    if (timeout != null && last != null) {
      final elapsed = DateTime.now().toUtc().difference(last);
      if (elapsed >= timeout) {
        await lockVault();
        return;
      }
    }

    await syncIndex();
  }

  void clearError() {
    if (_errorMessage != null || _errorCode != null) {
      _errorMessage = null;
      _errorCode = null;
      notifyListeners();
    }
  }

  /// Connects to [provider] and inspects whether a `vault.json` already exists.
  Future<void> connectProvider(
    CloudStorageProvider provider, {
    AccountProfile? account,
  }) async {
    _setBusy(true);
    _errorMessage = null;
    try {
      await provider.connect();
      _storage = provider;
      _activeAccount = account;
      if (account != null) {
        _securityMode = account.securityMode;
        if (_securityMode == VaultSecurityMode.chill &&
            !_hasAnyUltraSecureUnlockedSession()) {
          _autoLockDuration = null;
        } else if (_securityMode == VaultSecurityMode.ultraSecure) {
          _autoLockDuration ??= const Duration(minutes: 5);
        }
      }
      _vaultManager = VaultManager(
        storage: provider,
        crypto: _crypto,
        conflictStrategy: _conflictStrategy,
        revisionStore: _revisionStore,
      );
      _stage = AppStage.checkingVault;
      notifyListeners();

      final vaultId = await _vaultManager!.fetchRemoteVaultId();
      _remoteVaultId = vaultId;
      await _refreshBiometricState(vaultId);

      // In Chill mode, auto-unlock silently if this device already remembers
      // the vault's master key in its OS keychain (zero password prompt!).
      if (vaultId != null && _securityMode == VaultSecurityMode.chill) {
        final remembered = await biometricService.loadChillModeKey(
          sodium: _sodium,
          vaultId: vaultId,
        );
        if (remembered != null) {
          try {
            await _vaultManager!.unlockWithMasterKey(remembered);
            _lastSyncedAt = DateTime.now().toUtc();
            _enterUnlockedStage();
            return;
          } catch (_) {
            await biometricService.clearChillModeKey(vaultId);
          }
        }
      }

      _stage = vaultId != null ? AppStage.unlockVault : AppStage.createVault;
    } catch (e) {
      _errorMessage = e.toString();
      _activeAccount = null;
      _stage = AppStage.auth;
    } finally {
      _setBusy(false);
    }
  }

  /// Creates a new vault with [masterPassword] and holds the recovery key until
  /// the user explicitly confirms they saved it via [confirmRecoveryKeySaved].
  Future<void> createVault(
    String masterPassword, {
    Argon2Profile profile = Argon2Profile.moderate,
  }) async {
    final manager = _vaultManager;
    if (manager == null) return;

    _setBusy(true);
    _errorMessage = null;
    try {
      final recoveryKey = await manager.createVault(
        masterPassword,
        profile: profile,
      );
      _remoteVaultId = manager.config?.vaultId;
      _lastSyncedAt = DateTime.now().toUtc();
      await _refreshBiometricState(_remoteVaultId);
      await _persistChillModeKeyIfEnabled();
      _pendingRecoveryKey = recoveryKey;
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _setBusy(false);
    }
  }

  /// Marks the mandatory recovery key screen as acknowledged and enters the
  /// unlocked explorer.
  void confirmRecoveryKeySaved() {
    _pendingRecoveryKey = null;
    _enterUnlockedStage();
  }

  /// Unlocks an existing vault using [masterPassword].
  Future<void> unlockWithPassword(String masterPassword) async {
    final manager = _vaultManager;
    if (manager == null) return;

    _setBusy(true);
    _errorMessage = null;
    _errorCode = null;
    try {
      await manager.unlockWithPassword(masterPassword);
      _remoteVaultId = manager.config?.vaultId;
      _lastSyncedAt = DateTime.now().toUtc();
      await _refreshBiometricState(_remoteVaultId);
      await _persistChillModeKeyIfEnabled();
      _enterUnlockedStage();
    } on InvalidPasswordException {
      _errorCode = VaultUiErrorCode.invalidPassword;
      _errorMessage = 'Incorrect master password.';
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _setBusy(false);
    }
  }

  /// Unlocks an existing vault using the human-readable [recoveryKey].
  Future<void> unlockWithRecoveryKey(String recoveryKey) async {
    final manager = _vaultManager;
    if (manager == null) return;

    _setBusy(true);
    _errorMessage = null;
    _errorCode = null;
    try {
      await manager.unlockWithRecoveryKey(recoveryKey);
      _remoteVaultId = manager.config?.vaultId;
      _lastSyncedAt = DateTime.now().toUtc();
      await _refreshBiometricState(_remoteVaultId);
      await _persistChillModeKeyIfEnabled();
      _enterUnlockedStage();
    } on InvalidRecoveryKeyException {
      _errorCode = VaultUiErrorCode.invalidRecoveryKey;
      _errorMessage = 'Invalid or incorrect recovery key.';
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _setBusy(false);
    }
  }

  /// Prompts biometric authentication (Face ID / Touch ID / Windows Hello /
  /// Fingerprint) and unlocks the vault from the device's hardware keychain.
  Future<void> unlockWithBiometrics() async {
    final manager = _vaultManager;
    final vaultId = _remoteVaultId;
    if (manager == null || vaultId == null) return;

    _setBusy(true);
    _errorMessage = null;
    _errorCode = null;
    try {
      final masterKey = await biometricService.unlockMasterKey(
        sodium: _sodium,
        vaultId: vaultId,
      );
      if (masterKey == null) {
        _errorCode = VaultUiErrorCode.biometricCancelled;
        _errorMessage = 'Biometric authentication cancelled or key unavailable.';
        return;
      }
      await manager.unlockWithMasterKey(masterKey);
      _lastSyncedAt = DateTime.now().toUtc();
      _enterUnlockedStage();
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _setBusy(false);
    }
  }

  /// Enables or disables hardware-backed biometric unlock for the current vault.
  Future<bool> setBiometricUnlockEnabled(bool enabled) async {
    final manager = _vaultManager;
    final vaultId = manager?.config?.vaultId ?? _remoteVaultId;
    if (manager == null || vaultId == null || !manager.isUnlocked) {
      return false;
    }

    if (!enabled) {
      await biometricService.disableForVault(vaultId);
      _biometricEnabled = false;
      notifyListeners();
      return true;
    }

    final rawCopy = manager.runWithMasterKeyUnlocked(
      (bytes) => Uint8List.fromList(bytes),
    );
    try {
      final ok = await biometricService.enableForVault(
        vaultId: vaultId,
        rawMasterKey: rawCopy,
      );
      _biometricEnabled = ok;
      notifyListeners();
      return ok;
    } finally {
      rawCopy.fillRange(0, rawCopy.length, 0);
    }
  }

  /// Locks ALL unlocked vaults in memory, cancels the inactivity timer, zeros
  /// every master key in RAM, and wipes any temporary preview files.
  Future<void> lockVault() async {
    _cancelInactivityTimer();
    _lastActivityAt = null;
    // Refresh biometric button availability BEFORE wiping ConsolidatedSecureStorage
    // RAM cache so locking never reloads the entire secrets bundle back into RAM.
    await _refreshBiometricState(_remoteVaultId);
    _lockAllCachedSessions();
    _vaultManager?.lock();
    _pendingRecoveryKey = null;
    _folderBatch = null;
    _activeTransfer = null;
    await tempCache.wipeAll();
    ConsolidatedSecureStorage.instance.clearMemoryCache();
    _stage = _storage != null ? AppStage.unlockVault : AppStage.auth;
    notifyListeners();
  }

  /// Locks the active vault, clears any stored biometric key for this vault,
  /// and disconnects from the cloud storage provider.
  Future<void> disconnectCloud() async {
    final activeId = _activeAccount?.id;
    if (activeId != null) {
      _unlockedSessions.remove(activeId)?.vaultManager.lock();
    }
    final vaultId = _vaultManager?.config?.vaultId ?? _remoteVaultId;
    if (vaultId != null) {
      await biometricService.disableForVault(vaultId);
      await biometricService.clearChillModeKey(vaultId);
    }
    _vaultManager?.lock();
    _pendingRecoveryKey = null;
    _folderBatch = null;
    _activeTransfer = null;
    _biometricEnabled = false;
    _remoteVaultId = null;
    if (_unlockedSessions.isEmpty) {
      _cancelInactivityTimer();
      _lastActivityAt = null;
      await tempCache.wipeAll();
    }
    try {
      await _storage?.disconnect();
    } catch (_) {}
    _vaultManager = null;
    _storage = null;
    _activeAccount = null;
    _stage = AppStage.auth;
    notifyListeners();
  }

  Future<void> syncIndex() async {
    final manager = _vaultManager;
    if (manager == null || !manager.isUnlocked) return;
    _setBusy(true);
    _errorMessage = null;
    try {
      await manager.syncIndex();
      _lastSyncedAt = DateTime.now().toUtc();
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _setBusy(false);
    }
  }

  Future<VaultFolderEntry?> createFolder({
    required String name,
    String? parentId,
    String? accountId,
  }) async {
    recordUserActivity();
    final effectiveAccountId = accountId ?? _activeAccount?.id;
    final manager = _resolveManagerForAccount(effectiveAccountId);
    if (manager == null) return null;
    _errorMessage = null;
    try {
      final created = await manager.createFolder(
        name: name,
        parentId: parentId,
      );
      if (effectiveAccountId == _activeAccount?.id) {
        _lastSyncedAt = DateTime.now().toUtc();
      }
      await _autoMirrorFolderPath(
        manager,
        created.id,
        sourceAccountId: effectiveAccountId,
      );
      notifyListeners();
      return created;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  Future<void> renameFolder({
    required String folderId,
    required String newName,
  }) async {
    recordUserActivity();
    final manager = _vaultManager;
    if (manager == null) return;
    await manager.renameFolder(folderId: folderId, newName: newName);
    _lastSyncedAt = DateTime.now().toUtc();
    notifyListeners();
  }

  Future<void> deleteFolder(String folderId) async {
    recordUserActivity();
    final manager = _vaultManager;
    if (manager == null) return;
    await manager.deleteFolder(folderId);
    _lastSyncedAt = DateTime.now().toUtc();
    notifyListeners();
  }

  /// Shows an immediate preparation banner (e.g. scanning local folder or
  /// creating subfolder tree) so the user never sees a frozen "0%" bar.
  void showTransferPreparationStatus({
    required String label,
    required String statusDetail,
    required String? accountId,
    required String? rootFolderId,
    int? completedSteps,
    int? totalSteps,
  }) {
    final hasRatio =
        completedSteps != null && totalSteps != null && totalSteps > 0;
    _activeTransfer = TransferProgress(
      fileName: label,
      isUpload: true,
      bytesProcessed: hasRatio ? completedSteps : 0,
      totalBytes: hasRatio ? totalSteps : 0,
      batchLabel: label,
      batchCompletedFiles: _folderBatch?.completedFiles,
      batchTotalFiles: _folderBatch?.totalFiles,
      batchBytesProcessed: _folderBatch?.totalBytesProcessed,
      batchTotalBytes: _folderBatch?.totalBytes,
      targetAccountId: accountId,
      targetFolderId: rootFolderId,
      statusDetail: statusDetail,
      isIndeterminate: !hasRatio,
    );
    notifyListeners();
  }

  /// Resets the batch ETA clock right when actual file uploads begin (after
  /// subfolder creation finishes) so the ETA reflects real upload speed.
  void resetFolderBatchClock() {
    _folderBatch?.startedAt = DateTime.now();
  }

  /// Starts tracking overall progress for a multi-file folder upload or download.
  void beginFolderBatch({
    required String label,
    required int totalFiles,
    required int totalBytes,
    required String? accountId,
    required String? rootFolderId,
    bool isUpload = true,
  }) {
    _folderBatch = _FolderBatchState(
      label: label,
      totalFiles: totalFiles,
      totalBytes: totalBytes,
      accountId: accountId,
      rootFolderId: rootFolderId,
    );
    _activeTransfer = TransferProgress(
      fileName: label,
      isUpload: isUpload,
      bytesProcessed: 0,
      totalBytes: totalBytes,
      batchLabel: label,
      batchCompletedFiles: 0,
      batchTotalFiles: totalFiles,
      batchBytesProcessed: 0,
      batchTotalBytes: totalBytes,
      targetAccountId: accountId,
      targetFolderId: rootFolderId,
    );
    notifyListeners();
  }

  /// Updates the root vault folder ID for the active folder batch once created.
  void updateFolderBatchRootFolder(String? rootFolderId) {
    final batch = _folderBatch;
    if (batch == null) return;
    batch.rootFolderId = rootFolderId;
    final current = _activeTransfer;
    if (current != null && current.isBatch) {
      _activeTransfer = TransferProgress(
        fileName: current.fileName,
        isUpload: current.isUpload,
        bytesProcessed: current.bytesProcessed,
        totalBytes: current.totalBytes,
        batchLabel: batch.label,
        batchCompletedFiles: batch.completedFiles,
        batchTotalFiles: batch.totalFiles,
        batchBytesProcessed: batch.completedBytes,
        batchTotalBytes: batch.totalBytes,
        targetAccountId: batch.accountId,
        targetFolderId: rootFolderId,
      );
      notifyListeners();
    }
  }

  /// Records completion of one file within the active folder batch.
  void advanceFolderBatchFile(int completedFileBytes) {
    final batch = _folderBatch;
    if (batch == null) return;
    batch.completedFiles += 1;
    batch.completedBytes += completedFileBytes;
  }

  /// Ends the active folder batch and clears the transfer banner.
  void endFolderBatch() {
    _folderBatch = null;
    _activeTransfer = null;
    notifyListeners();
  }

  /// Returns the decrypted [VaultIndex] for [accountId] if unlocked.
  VaultIndex? indexForAccount(String? accountId) {
    final manager = _resolveManagerForAccount(accountId ?? _activeAccount?.id);
    if (manager == null || !manager.isUnlocked) return null;
    return manager.currentIndex;
  }

  /// Ensures an entire nested folder tree exists in ONE SINGLE `index.enc`
  /// commit (fast and atomic even for hundreds of subfolders).
  Future<Map<String, String>> ensureFolderTree({
    required String? baseParentId,
    required List<List<String>> relativeFolderPaths,
    String? accountId,
  }) async {
    recordUserActivity();
    final effectiveAccountId = accountId ?? _activeAccount?.id;
    final manager = _resolveManagerForAccount(effectiveAccountId);
    if (manager == null) return const {};
    _errorMessage = null;
    try {
      final result = await manager.ensureFolderTree(
        baseParentId: baseParentId,
        relativeFolderPaths: relativeFolderPaths,
      );
      if (effectiveAccountId == _activeAccount?.id) {
        _lastSyncedAt = DateTime.now().toUtc();
      }
      notifyListeners();
      return result;
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  /// Returns an existing subfolder named [name] under [parentId], or creates it.
  Future<VaultFolderEntry?> ensureFolderByName({
    required String name,
    String? parentId,
    String? accountId,
  }) async {
    final effectiveAccountId = accountId ?? _activeAccount?.id;
    final idx = indexForAccount(effectiveAccountId);
    if (idx != null) {
      for (final f in idx.folders) {
        if (f.parentId == parentId && f.name == name) {
          return f;
        }
      }
    }
    return createFolder(
      name: name,
      parentId: parentId,
      accountId: effectiveAccountId,
    );
  }

  Future<void> uploadFile({
    required String name,
    required Stream<List<int>> plaintextStream,
    required int plaintextSize,
    required String mimeType,
    String? folderId,
    String? accountId,
  }) async {
    recordUserActivity();
    final effectiveAccountId = accountId ?? _activeAccount?.id;
    final manager = _resolveManagerForAccount(effectiveAccountId);
    if (manager == null) return;

    final vaultLabel = _profileForAccount(effectiveAccountId)?.label;
    final batch = (_folderBatch != null && _folderBatch!.accountId == effectiveAccountId)
        ? _folderBatch
        : null;
    final uploadToken = batch?.allocateToken();

    final uploadStartedAt = DateTime.now();

    TransferProgress buildProgress(int processed, int total) {
      if (batch != null && uploadToken != null) {
        batch.inFlightBytes[uploadToken] = processed;
      }
      final displayFileName =
          (vaultLabel != null && vaultLabel.isNotEmpty && effectiveAccountId != _activeAccount?.id)
              ? '$vaultLabel • $name'
              : name;

      double? bps;
      Duration? eta;
      if (batch != null) {
        final metrics = batch.computeRateAndEta();
        bps = metrics.bytesPerSecond;
        eta = metrics.eta;
      } else {
        final elapsedMs =
            DateTime.now().difference(uploadStartedAt).inMilliseconds;
        if (elapsedMs >= 400 && processed > 0) {
          bps = processed / (elapsedMs / 1000.0);
          final remaining = total - processed;
          eta = (bps > 1 && remaining > 0)
              ? Duration(seconds: (remaining / bps).ceil())
              : Duration.zero;
        }
      }

      return TransferProgress(
        fileName: displayFileName,
        isUpload: true,
        bytesProcessed: processed,
        totalBytes: total,
        batchLabel: batch?.label,
        batchCompletedFiles: batch?.completedFiles,
        batchTotalFiles: batch?.totalFiles,
        batchBytesProcessed: batch?.totalBytesProcessed,
        batchTotalBytes: batch?.totalBytes,
        targetAccountId: effectiveAccountId,
        targetFolderId: batch?.rootFolderId ?? folderId,
        bytesPerSecond: bps,
        estimatedRemaining: eta,
      );
    }

    _activeTransfer = buildProgress(0, plaintextSize);
    notifyListeners();

    var lastProgressNotify = DateTime.now();

    try {
      final uploaded = await manager.uploadFile(
        name: name,
        plaintextStream: plaintextStream,
        plaintextSize: plaintextSize,
        mimeType: mimeType,
        folderId: folderId,
        onProgress: (processed, total) {
          final now = DateTime.now();
          // Keep inactivity timer alive while a transfer is actively running.
          _lastActivityAt = now.toUtc();
          _resetInactivityTimer();
          _activeTransfer = buildProgress(processed, total);
          // Throttle UI rebuilds to ~10/sec (always emit on completion) so
          // high-speed fiber uploads are never slowed down by Flutter repaints.
          if (processed >= total ||
              now.difference(lastProgressNotify).inMilliseconds >= 100) {
            lastProgressNotify = now;
            notifyListeners();
          }
        },
      );
      if (effectiveAccountId == _activeAccount?.id) {
        _lastSyncedAt = DateTime.now().toUtc();
      }
      if (batch != null && uploadToken != null) {
        batch.inFlightBytes.remove(uploadToken);
        batch.completedFiles += 1;
        batch.completedBytes += plaintextSize;
        final metrics = batch.computeRateAndEta();
        _activeTransfer = TransferProgress(
          fileName: _activeTransfer?.fileName ?? name,
          isUpload: true,
          bytesProcessed: plaintextSize,
          totalBytes: plaintextSize,
          batchLabel: batch.label,
          batchCompletedFiles: batch.completedFiles,
          batchTotalFiles: batch.totalFiles,
          batchBytesProcessed: batch.totalBytesProcessed,
          batchTotalBytes: batch.totalBytes,
          targetAccountId: effectiveAccountId,
          targetFolderId: batch.rootFolderId ?? folderId,
          bytesPerSecond: metrics.bytesPerSecond,
          estimatedRemaining: metrics.eta,
        );
        notifyListeners();
      }
      await _autoMirrorUploadedFile(
        manager,
        uploaded,
        sourceAccountId: effectiveAccountId,
      );
    } finally {
      if (batch != null && uploadToken != null) {
        batch.inFlightBytes.remove(uploadToken);
      } else if (batch == null) {
        _activeTransfer = null;
        notifyListeners();
      }
    }
  }

  Future<Uint8List> downloadFileBytes(VaultFileEntry file) async {
    recordUserActivity();
    final manager = _vaultManager;
    if (manager == null) {
      throw const VaultLockedException();
    }

    final downloadStartedAt = DateTime.now();
    var lastProgressNotify = downloadStartedAt;

    _activeTransfer = TransferProgress(
      fileName: file.name,
      isUpload: false,
      bytesProcessed: 0,
      totalBytes: file.size,
      targetAccountId: _activeAccount?.id,
      targetFolderId: file.folderId,
    );
    notifyListeners();

    try {
      final builder = BytesBuilder(copy: false);
      final stream = manager.downloadFile(
        file.id,
        onProgress: (processed, total) {
          final now = DateTime.now();
          final elapsedMs = now.difference(downloadStartedAt).inMilliseconds;
          double? bps;
          Duration? eta;
          if (elapsedMs >= 400 && processed > 0) {
            bps = processed / (elapsedMs / 1000.0);
            final remaining = total - processed;
            eta = (bps > 1 && remaining > 0)
                ? Duration(seconds: (remaining / bps).ceil())
                : Duration.zero;
          }
          _activeTransfer = TransferProgress(
            fileName: file.name,
            isUpload: false,
            bytesProcessed: processed,
            totalBytes: total,
            targetAccountId: _activeAccount?.id,
            targetFolderId: file.folderId,
            bytesPerSecond: bps,
            estimatedRemaining: eta,
          );
          if (processed >= total ||
              now.difference(lastProgressNotify).inMilliseconds >= 100) {
            lastProgressNotify = now;
            notifyListeners();
          }
        },
      );
      await for (final chunk in stream) {
        builder.add(chunk);
      }
      return builder.takeBytes();
    } finally {
      _activeTransfer = null;
      notifyListeners();
    }
  }

  /// Streams and decrypts [file] directly to [destinationFile] on disk with
  /// constant RAM usage (no full-file RAM buffering). Writes to a `.zkvpart`
  /// staging file and renames atomically ONLY after AEAD + SHA-256 verification
  /// succeeds.
  Future<void> downloadFileToFile(
    VaultFileEntry file,
    File destinationFile, {
    String? accountId,
  }) async {
    recordUserActivity();
    final effectiveAccountId = accountId ?? _activeAccount?.id;
    final manager = _resolveManagerForAccount(effectiveAccountId);
    if (manager == null) {
      throw const VaultLockedException();
    }

    final batch =
        (_folderBatch != null && _folderBatch!.accountId == effectiveAccountId)
            ? _folderBatch
            : null;
    final downloadToken = batch?.allocateToken();
    final startedAt = DateTime.now();
    var lastProgressNotify = startedAt;

    TransferProgress buildProgress(int processed, int total) {
      if (batch != null && downloadToken != null) {
        batch.inFlightBytes[downloadToken] = processed;
      }
      double? bps;
      Duration? eta;
      if (batch != null) {
        final metrics = batch.computeRateAndEta();
        bps = metrics.bytesPerSecond;
        eta = metrics.eta;
      } else {
        final elapsedMs = DateTime.now().difference(startedAt).inMilliseconds;
        if (elapsedMs >= 400 && processed > 0) {
          bps = processed / (elapsedMs / 1000.0);
          final remaining = total - processed;
          eta = (bps > 1 && remaining > 0)
              ? Duration(seconds: (remaining / bps).ceil())
              : Duration.zero;
        }
      }
      return TransferProgress(
        fileName: file.name,
        isUpload: false,
        bytesProcessed: processed,
        totalBytes: total,
        batchLabel: batch?.label,
        batchCompletedFiles: batch?.completedFiles,
        batchTotalFiles: batch?.totalFiles,
        batchBytesProcessed: batch?.totalBytesProcessed,
        batchTotalBytes: batch?.totalBytes,
        targetAccountId: effectiveAccountId,
        targetFolderId: batch?.rootFolderId ?? file.folderId,
        bytesPerSecond: bps,
        estimatedRemaining: eta,
      );
    }

    _activeTransfer = buildProgress(0, file.size);
    notifyListeners();

    await destinationFile.parent.create(recursive: true);
    final partFile = File('${destinationFile.path}.zkvpart');
    final sink = partFile.openWrite();

    try {
      final stream = manager.downloadFile(
        file.id,
        onProgress: (processed, total) {
          final now = DateTime.now();
          _lastActivityAt = now.toUtc();
          _resetInactivityTimer();
          _activeTransfer = buildProgress(processed, total);
          if (processed >= total ||
              now.difference(lastProgressNotify).inMilliseconds >= 100) {
            lastProgressNotify = now;
            notifyListeners();
          }
        },
      );
      await for (final chunk in stream) {
        sink.add(chunk);
      }
      await sink.flush();
      await sink.close();

      if (await destinationFile.exists()) {
        await destinationFile.delete();
      }
      await partFile.rename(destinationFile.path);

      if (batch != null && downloadToken != null) {
        batch.inFlightBytes.remove(downloadToken);
        batch.completedFiles += 1;
        batch.completedBytes += file.size;
        final metrics = batch.computeRateAndEta();
        _activeTransfer = TransferProgress(
          fileName: file.name,
          isUpload: false,
          bytesProcessed: file.size,
          totalBytes: file.size,
          batchLabel: batch.label,
          batchCompletedFiles: batch.completedFiles,
          batchTotalFiles: batch.totalFiles,
          batchBytesProcessed: batch.totalBytesProcessed,
          batchTotalBytes: batch.totalBytes,
          targetAccountId: effectiveAccountId,
          targetFolderId: batch.rootFolderId ?? file.folderId,
          bytesPerSecond: metrics.bytesPerSecond,
          estimatedRemaining: metrics.eta,
        );
        notifyListeners();
      }
    } catch (_) {
      try {
        await sink.close();
      } catch (_) {}
      try {
        if (await partFile.exists()) await partFile.delete();
      } catch (_) {}
      rethrow;
    } finally {
      if (batch != null && downloadToken != null) {
        batch.inFlightBytes.remove(downloadToken);
      } else if (batch == null) {
        _activeTransfer = null;
        notifyListeners();
      }
    }
  }

  Future<void> renameFile({
    required String fileId,
    required String newName,
  }) async {
    recordUserActivity();
    final manager = _vaultManager;
    if (manager == null) return;
    await manager.renameFile(fileId: fileId, newName: newName);
    _lastSyncedAt = DateTime.now().toUtc();
    notifyListeners();
  }

  Future<void> moveFile({
    required String fileId,
    required String? targetFolderId,
  }) async {
    recordUserActivity();
    final manager = _vaultManager;
    if (manager == null) return;
    await manager.moveFile(fileId: fileId, targetFolderId: targetFolderId);
    _lastSyncedAt = DateTime.now().toUtc();
    notifyListeners();
  }

  Future<void> moveFolder({
    required String folderId,
    required String? targetParentId,
  }) async {
    recordUserActivity();
    final manager = _vaultManager;
    if (manager == null) return;
    await manager.moveFolder(
      folderId: folderId,
      targetParentId: targetParentId,
    );
    _lastSyncedAt = DateTime.now().toUtc();
    notifyListeners();
  }

  Future<void> deleteFile(String fileId) async {
    recordUserActivity();
    final manager = _vaultManager;
    if (manager == null) return;
    await manager.deleteFile(fileId);
    _lastSyncedAt = DateTime.now().toUtc();
    notifyListeners();
  }

  /// Mirrors a single [file] from the currently active vault to every unlocked
  /// vault listed in [targetAccountIds].
  ///
  /// Each target vault re-encrypts the stream with its own independent master
  /// key. Files that already exist at the destination with the same name and
  /// size are skipped to avoid redundant uploads.
  Future<MultiVaultSyncSummary> syncFileToVaults({
    required VaultFileEntry file,
    required List<String> targetAccountIds,
  }) async {
    recordUserActivity();
    final source = _vaultManager;
    if (source == null || !source.isUnlocked) {
      return const MultiVaultSyncSummary(
        copiedFiles: 0,
        skippedFiles: 0,
        targetVaultCount: 0,
        errors: ['Source vault is locked.'],
      );
    }

    var copied = 0;
    var skipped = 0;
    var syncedVaults = 0;
    final errors = <String>[];

    try {
      for (final targetId in targetAccountIds) {
        if (targetId == _activeAccount?.id) continue;
        final session = _unlockedSessions[targetId];
        if (session == null || !session.vaultManager.isUnlocked) {
          errors.add('Vault $targetId is locked.');
          continue;
        }
        final target = session.vaultManager;
        final existing = target.currentIndex.files.any(
          (f) =>
              f.folderId == null &&
              f.name == file.name &&
              f.size == file.size,
        );
        if (existing) {
          skipped++;
          syncedVaults++;
          continue;
        }

        final stream = source.downloadFile(
          file.id,
          onProgress: (processed, total) {
            _activeTransfer = TransferProgress(
              fileName: '${file.name} → ${session.account.label}',
              isUpload: true,
              bytesProcessed: processed,
              totalBytes: total,
            );
            notifyListeners();
          },
        );
        await target.uploadFile(
          name: file.name,
          plaintextStream: stream,
          plaintextSize: file.size,
          mimeType: file.mimeType,
          folderId: null,
        );
        session.lastSyncedAt = DateTime.now().toUtc();
        copied++;
        syncedVaults++;
      }
    } catch (e) {
      errors.add(e.toString());
    } finally {
      _activeTransfer = null;
      notifyListeners();
    }

    return MultiVaultSyncSummary(
      copiedFiles: copied,
      skippedFiles: skipped,
      targetVaultCount: syncedVaults,
      errors: errors,
    );
  }

  /// Recursively mirrors [sourceFolderId] (or the entire active vault root when
  /// `null`) into every unlocked vault listed in [targetAccountIds].
  ///
  /// Each destination vault keeps its own independent master key and zero-
  /// knowledge encryption; existing identical files (same name & size in the
  /// target folder) are skipped automatically.
  Future<MultiVaultSyncSummary> syncFolderToVaults({
    required String? sourceFolderId,
    required List<String> targetAccountIds,
  }) async {
    recordUserActivity();
    final source = _vaultManager;
    final sourceIndex = source?.currentIndex;
    if (source == null || sourceIndex == null || !source.isUnlocked) {
      return const MultiVaultSyncSummary(
        copiedFiles: 0,
        skippedFiles: 0,
        targetVaultCount: 0,
        errors: ['Source vault is locked.'],
      );
    }

    final rootSourceFolder = sourceFolderId == null
        ? null
        : sourceIndex.folders.cast<VaultFolderEntry?>().firstWhere(
              (f) => f?.id == sourceFolderId,
              orElse: () => null,
            );

    var copied = 0;
    var skipped = 0;
    var syncedVaults = 0;
    final errors = <String>[];

    Future<void> mirrorLevel({
      required _UnlockedVaultSession targetSession,
      required String? srcParentId,
      required String? dstParentId,
    }) async {
      final target = targetSession.vaultManager;
      final srcFiles =
          sourceIndex.files.where((f) => f.folderId == srcParentId).toList();
      final srcSubfolders =
          sourceIndex.folders.where((f) => f.parentId == srcParentId).toList();

      for (final file in srcFiles) {
        final targetIdx = target.currentIndex;
        final alreadyExists = targetIdx.files.any(
          (f) =>
              f.folderId == dstParentId &&
              f.name == file.name &&
              f.size == file.size,
        );
        if (alreadyExists) {
          skipped++;
          continue;
        }

        final stream = source.downloadFile(
          file.id,
          onProgress: (processed, total) {
            _activeTransfer = TransferProgress(
              fileName: '${file.name} → ${targetSession.account.label}',
              isUpload: true,
              bytesProcessed: processed,
              totalBytes: total,
            );
            notifyListeners();
          },
        );
        await target.uploadFile(
          name: file.name,
          plaintextStream: stream,
          plaintextSize: file.size,
          mimeType: file.mimeType,
          folderId: dstParentId,
        );
        copied++;
      }

      for (final sub in srcSubfolders) {
        final targetIdx = target.currentIndex;
        final existingFolder = targetIdx.folders
            .cast<VaultFolderEntry?>()
            .firstWhere(
              (f) => f?.parentId == dstParentId && f?.name == sub.name,
              orElse: () => null,
            );
        final dstSub = existingFolder ??
            await target.createFolder(name: sub.name, parentId: dstParentId);
        await mirrorLevel(
          targetSession: targetSession,
          srcParentId: sub.id,
          dstParentId: dstSub.id,
        );
      }
    }

    try {
      for (final targetId in targetAccountIds) {
        if (targetId == _activeAccount?.id) continue;
        final session = _unlockedSessions[targetId];
        if (session == null || !session.vaultManager.isUnlocked) {
          errors.add('Vault $targetId is locked.');
          continue;
        }

        String? dstRootId;
        if (rootSourceFolder != null) {
          final existing = session.vaultManager.currentIndex.folders
              .cast<VaultFolderEntry?>()
              .firstWhere(
                (f) => f?.parentId == null && f?.name == rootSourceFolder.name,
                orElse: () => null,
              );
          final created = existing ??
              await session.vaultManager.createFolder(
                name: rootSourceFolder.name,
                parentId: null,
              );
          dstRootId = created.id;
        }

        await mirrorLevel(
          targetSession: session,
          srcParentId: sourceFolderId,
          dstParentId: dstRootId,
        );
        session.lastSyncedAt = DateTime.now().toUtc();
        syncedVaults++;
      }
    } catch (e) {
      errors.add(e.toString());
    } finally {
      _activeTransfer = null;
      notifyListeners();
    }

    return MultiVaultSyncSummary(
      copiedFiles: copied,
      skippedFiles: skipped,
      targetVaultCount: syncedVaults,
      errors: errors,
    );
  }

  Future<String?> _ensureFolderPathInTarget(
    VaultIndex sourceIndex,
    VaultManager target,
    String? sourceFolderId,
  ) async {
    if (sourceFolderId == null) return null;
    final chain = <String>[];
    String? cursor = sourceFolderId;
    final visited = <String>{};
    while (cursor != null && visited.add(cursor)) {
      final idx = sourceIndex.folders.indexWhere((f) => f.id == cursor);
      if (idx == -1) break;
      final folder = sourceIndex.folders[idx];
      chain.add(folder.name);
      cursor = folder.parentId;
    }

    String? dstParentId;
    for (final folderName in chain.reversed) {
      final existing = target.currentIndex.folders
          .cast<VaultFolderEntry?>()
          .firstWhere(
            (f) => f?.parentId == dstParentId && f?.name == folderName,
            orElse: () => null,
          );
      final dstFolder = existing ??
          await target.createFolder(name: folderName, parentId: dstParentId);
      dstParentId = dstFolder.id;
    }
    return dstParentId;
  }

  Future<void> _autoMirrorFolderPath(
    VaultManager source,
    String folderId, {
    String? sourceAccountId,
  }) async {
    final effectiveSourceId = sourceAccountId ?? _activeAccount?.id;
    final targets =
        _profileForAccount(effectiveSourceId)?.autoMirrorTargetIds ?? const [];
    if (targets.isEmpty) return;

    for (final targetId in targets) {
      if (targetId == effectiveSourceId) continue;
      final session = _unlockedSessions[targetId];
      if (session == null || !session.vaultManager.isUnlocked) continue;
      try {
        await _ensureFolderPathInTarget(
          source.currentIndex,
          session.vaultManager,
          folderId,
        );
        session.lastSyncedAt = DateTime.now().toUtc();
      } catch (_) {
        // Never fail the primary vault action if a secondary mirror is offline.
      }
    }
  }

  Future<void> _autoMirrorUploadedFile(
    VaultManager source,
    VaultFileEntry uploaded, {
    String? sourceAccountId,
  }) async {
    final effectiveSourceId = sourceAccountId ?? _activeAccount?.id;
    final targets =
        _profileForAccount(effectiveSourceId)?.autoMirrorTargetIds ?? const [];
    if (targets.isEmpty) return;

    for (final targetId in targets) {
      if (targetId == effectiveSourceId) continue;
      final session = _unlockedSessions[targetId];
      if (session == null || !session.vaultManager.isUnlocked) continue;
      try {
        final target = session.vaultManager;
        final dstFolderId = await _ensureFolderPathInTarget(
          source.currentIndex,
          target,
          uploaded.folderId,
        );
        final alreadyExists = target.currentIndex.files.any(
          (f) =>
              f.folderId == dstFolderId &&
              f.name == uploaded.name &&
              f.size == uploaded.size,
        );
        if (alreadyExists) continue;

        final stream = source.downloadFile(
          uploaded.id,
          onProgress: (processed, total) {
            _activeTransfer = TransferProgress(
              fileName: '${uploaded.name} → ${session.account.label}',
              isUpload: true,
              bytesProcessed: processed,
              totalBytes: total,
            );
            notifyListeners();
          },
        );
        await target.uploadFile(
          name: uploaded.name,
          plaintextStream: stream,
          plaintextSize: uploaded.size,
          mimeType: uploaded.mimeType,
          folderId: dstFolderId,
        );
        session.lastSyncedAt = DateTime.now().toUtc();
      } catch (_) {
        // Keep primary upload intact if a secondary mirror fails.
      }
    }
  }

  /// Catches up any unlocked source vaults that have [targetAccountId]
  /// configured as an automatic mirror target (e.g. if Drive 2 was unlocked
  /// after files were already uploaded to Drive 1).
  Future<MultiVaultSyncSummary> catchUpAutoMirrorsFor(
    String targetAccountId,
  ) async {
    final targetSession = _unlockedSessions[targetAccountId];
    if (targetSession == null || !targetSession.vaultManager.isUnlocked) {
      return const MultiVaultSyncSummary(
        copiedFiles: 0,
        skippedFiles: 0,
        targetVaultCount: 0,
      );
    }

    var totalCopied = 0;
    var totalSkipped = 0;
    final errors = <String>[];

    for (final srcSession in _unlockedSessions.values.toList()) {
      if (srcSession.account.id == targetAccountId) continue;
      final freshProfile = _accounts.cast<AccountProfile?>().firstWhere(
            (a) => a?.id == srcSession.account.id,
            orElse: () => srcSession.account,
          );
      if (freshProfile == null ||
          !freshProfile.autoMirrorTargetIds.contains(targetAccountId)) {
        continue;
      }
      if (!srcSession.vaultManager.isUnlocked) continue;

      final srcIndex = srcSession.vaultManager.currentIndex;
      for (final file in srcIndex.files) {
        try {
          final dstFolderId = await _ensureFolderPathInTarget(
            srcIndex,
            targetSession.vaultManager,
            file.folderId,
          );
          final exists = targetSession.vaultManager.currentIndex.files.any(
            (f) =>
                f.folderId == dstFolderId &&
                f.name == file.name &&
                f.size == file.size,
          );
          if (exists) {
            totalSkipped++;
            continue;
          }
          final stream = srcSession.vaultManager.downloadFile(file.id);
          await targetSession.vaultManager.uploadFile(
            name: file.name,
            plaintextStream: stream,
            plaintextSize: file.size,
            mimeType: file.mimeType,
            folderId: dstFolderId,
          );
          totalCopied++;
        } catch (e) {
          errors.add(e.toString());
        }
      }
      targetSession.lastSyncedAt = DateTime.now().toUtc();
    }

    if (totalCopied > 0) {
      notifyListeners();
    }
    return MultiVaultSyncSummary(
      copiedFiles: totalCopied,
      skippedFiles: totalSkipped,
      targetVaultCount: totalCopied > 0 || totalSkipped > 0 ? 1 : 0,
      errors: errors,
    );
  }

  void _enterUnlockedStage() {
    _stage = AppStage.unlocked;
    _saveCurrentSessionIfUnlocked();
    _lastActivityAt = DateTime.now().toUtc();
    _resetInactivityTimer();
    notifyListeners();
    final newlyUnlockedId = _activeAccount?.id;
    if (newlyUnlockedId != null) {
      catchUpAutoMirrorsFor(newlyUnlockedId);
    }
  }

  void _resetInactivityTimer() {
    _cancelInactivityTimer();
    final duration = _autoLockDuration;
    if (duration == null) return;
    if (_stage != AppStage.unlocked && _unlockedSessions.isEmpty) return;
    _inactivityTimer = Timer(duration, () {
      lockVault();
    });
  }

  void _cancelInactivityTimer() {
    _inactivityTimer?.cancel();
    _inactivityTimer = null;
  }

  Future<void> _refreshBiometricState(String? vaultId) async {
    _biometricSupported = await biometricService.isSupported();
    _biometricEnabled = vaultId != null &&
        _biometricSupported &&
        await biometricService.isEnabledForVault(vaultId);
  }

  void _setBusy(bool value) {
    _isBusy = value;
    notifyListeners();
  }
}

class _UnlockedVaultSession {
  _UnlockedVaultSession({
    required this.account,
    required this.storage,
    required this.vaultManager,
    this.remoteVaultId,
    this.lastSyncedAt,
  });

  final AccountProfile account;
  final CloudStorageProvider storage;
  final VaultManager vaultManager;
  String? remoteVaultId;
  DateTime? lastSyncedAt;
}
