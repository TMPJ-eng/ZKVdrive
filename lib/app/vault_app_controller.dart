import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:sodium_libs/sodium_libs_sumo.dart';

import '../core/crypto/crypto.dart';
import '../core/storage/storage.dart';
import '../core/vault/vault.dart';
import 'account_profile.dart';
import 'biometric_vault_service.dart';
import 'locale_preferences.dart';
import 'secure_temp_cache.dart';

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

/// Active streaming transfer progress (encryption + upload, or download + decryption).
class TransferProgress {
  const TransferProgress({
    required this.fileName,
    required this.isUpload,
    required this.bytesProcessed,
    required this.totalBytes,
  });

  final String fileName;
  final bool isUpload;
  final int bytesProcessed;
  final int totalBytes;

  double get fraction =>
      totalBytes <= 0 ? 0.0 : (bytesProcessed / totalBytes).clamp(0.0, 1.0);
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
    Duration? autoLockDuration = const Duration(minutes: 5),
  })  : _storage = initialStorage,
        tempCache = tempCache ?? SecureTempCache(),
        biometricService = biometricService ?? BiometricVaultService(),
        _localeStore = localeStore ?? SharedPreferencesLocaleStore(),
        _accountStore = accountStore ?? SharedPreferencesAccountRegistryStore(),
        // ignore: prefer_initializing_formals
        _autoLockDuration = autoLockDuration;

  final SodiumSumo _sodium;
  final VaultCryptoEngine _crypto;
  final SecureTempCache tempCache;
  final BiometricVaultService biometricService;
  final LocalePreferenceStore _localeStore;
  final AccountRegistryStore _accountStore;

  CloudStorageProvider? _storage;
  VaultManager? _vaultManager;

  AppStage _stage = AppStage.auth;
  ThemeMode _themeMode = ThemeMode.system;
  Locale? _locale;
  List<AccountProfile> _accounts = const [];
  AccountProfile? _activeAccount;
  String? _savedGoogleClientId;
  String? _savedGoogleClientSecret;
  final Map<String, _UnlockedVaultSession> _unlockedSessions = {};
  VaultConflictStrategy _conflictStrategy = VaultConflictStrategy.pullAndMerge;
  Duration? _autoLockDuration;
  DateTime? _lastActivityAt;
  Timer? _inactivityTimer;
  DateTime? _lastSyncedAt;

  bool _isBusy = false;
  bool _biometricSupported = false;
  bool _biometricEnabled = false;
  String? _remoteVaultId;
  VaultUiErrorCode? _errorCode;
  String? _errorMessage;
  String? _pendingRecoveryKey;
  TransferProgress? _activeTransfer;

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
    _storage = session.storage;
    _vaultManager = session.vaultManager;
    _remoteVaultId = session.remoteVaultId;
    _lastSyncedAt = session.lastSyncedAt;
    _pendingRecoveryKey = null;
    _activeTransfer = null;
    _errorMessage = null;
    _errorCode = null;
    _enterUnlockedStage();
    _refreshBiometricState(_remoteVaultId).then((_) => notifyListeners());
    return true;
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

  void _lockAllCachedSessions() {
    for (final session in _unlockedSessions.values) {
      session.vaultManager.lock();
    }
    _unlockedSessions.clear();
  }
  VaultConflictStrategy get conflictStrategy => _conflictStrategy;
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
    _lockAllCachedSessions();
    _vaultManager?.lock();
    super.dispose();
  }

  void setThemeMode(ThemeMode mode) {
    _themeMode = mode;
    notifyListeners();
  }

  /// Loads saved locale, multi-account list, and optional saved Google Client ID.
  Future<void> loadSavedPreferences() async {
    await loadSavedLocale();
    _accounts = await _accountStore.readAccounts();
    _savedGoogleClientId = await _accountStore.readSavedGoogleClientId();
    _savedGoogleClientSecret =
        await _accountStore.readSavedGoogleClientSecret();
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

  /// Removes a saved account profile from the registry.
  Future<void> removeAccount(String accountId) async {
    final cached = _unlockedSessions.remove(accountId);
    cached?.vaultManager.lock();
    if (_activeAccount?.id == accountId) {
      await disconnectCloud();
    }
    _accounts = _accounts.where((a) => a.id != accountId).toList();
    await _accountStore.writeAccounts(_accounts);
    notifyListeners();
  }

  /// Returns to the multi-account home screen so the user can pick or add
  /// another vault, while keeping already-unlocked vaults cached in RAM until
  /// the user explicitly locks the app or the inactivity timer fires.
  Future<void> switchAccount() async {
    _saveCurrentSessionIfUnlocked();
    _pendingRecoveryKey = null;
    _activeTransfer = null;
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
      _vaultManager = VaultManager(
        storage: provider,
        crypto: _crypto,
        conflictStrategy: _conflictStrategy,
      );
      _stage = AppStage.checkingVault;
      notifyListeners();

      final vaultId = await _vaultManager!.fetchRemoteVaultId();
      _remoteVaultId = vaultId;
      await _refreshBiometricState(vaultId);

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
    _lockAllCachedSessions();
    _vaultManager?.lock();
    _pendingRecoveryKey = null;
    _activeTransfer = null;
    await tempCache.wipeAll();
    await _refreshBiometricState(_remoteVaultId);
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
    }
    _vaultManager?.lock();
    _pendingRecoveryKey = null;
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
  }) async {
    recordUserActivity();
    final manager = _vaultManager;
    if (manager == null) return null;
    _errorMessage = null;
    try {
      final created = await manager.createFolder(
        name: name,
        parentId: parentId,
      );
      _lastSyncedAt = DateTime.now().toUtc();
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

  Future<void> uploadFile({
    required String name,
    required Stream<List<int>> plaintextStream,
    required int plaintextSize,
    required String mimeType,
    String? folderId,
  }) async {
    recordUserActivity();
    final manager = _vaultManager;
    if (manager == null) return;

    _activeTransfer = TransferProgress(
      fileName: name,
      isUpload: true,
      bytesProcessed: 0,
      totalBytes: plaintextSize,
    );
    notifyListeners();

    try {
      await manager.uploadFile(
        name: name,
        plaintextStream: plaintextStream,
        plaintextSize: plaintextSize,
        mimeType: mimeType,
        folderId: folderId,
        onProgress: (processed, total) {
          _activeTransfer = TransferProgress(
            fileName: name,
            isUpload: true,
            bytesProcessed: processed,
            totalBytes: total,
          );
          notifyListeners();
        },
      );
      _lastSyncedAt = DateTime.now().toUtc();
    } finally {
      _activeTransfer = null;
      notifyListeners();
    }
  }

  Future<Uint8List> downloadFileBytes(VaultFileEntry file) async {
    recordUserActivity();
    final manager = _vaultManager;
    if (manager == null) {
      throw const VaultLockedException();
    }

    _activeTransfer = TransferProgress(
      fileName: file.name,
      isUpload: false,
      bytesProcessed: 0,
      totalBytes: file.size,
    );
    notifyListeners();

    try {
      final builder = BytesBuilder(copy: false);
      final stream = manager.downloadFile(
        file.id,
        onProgress: (processed, total) {
          _activeTransfer = TransferProgress(
            fileName: file.name,
            isUpload: false,
            bytesProcessed: processed,
            totalBytes: total,
          );
          notifyListeners();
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

  Future<void> deleteFile(String fileId) async {
    recordUserActivity();
    final manager = _vaultManager;
    if (manager == null) return;
    await manager.deleteFile(fileId);
    _lastSyncedAt = DateTime.now().toUtc();
    notifyListeners();
  }

  void _enterUnlockedStage() {
    _stage = AppStage.unlocked;
    _saveCurrentSessionIfUnlocked();
    _lastActivityAt = DateTime.now().toUtc();
    _resetInactivityTimer();
    notifyListeners();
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
