import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../core/crypto/crypto.dart';
import '../core/storage/storage.dart';
import '../core/vault/vault.dart';
import 'secure_temp_cache.dart';

/// High-level navigation stage of the ZKVdrive application.
enum AppStage {
  /// User has not connected a cloud provider yet.
  auth,

  /// Cloud connected; checking whether `vault.json` exists remotely.
  checkingVault,

  /// No `vault.json` found — create master password & confirm recovery key.
  createVault,

  /// `vault.json` exists — enter master password or recovery key to unlock.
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
/// [VaultCryptoEngine], [VaultManager], and [SecureTempCache].
class VaultAppController extends ChangeNotifier {
  VaultAppController({
    required this._crypto,
    CloudStorageProvider? initialStorage,
    SecureTempCache? tempCache,
  })  : _storage = initialStorage,
        tempCache = tempCache ?? SecureTempCache();

  final VaultCryptoEngine _crypto;
  final SecureTempCache tempCache;

  CloudStorageProvider? _storage;
  VaultManager? _vaultManager;

  AppStage _stage = AppStage.auth;
  ThemeMode _themeMode = ThemeMode.system;
  VaultConflictStrategy _conflictStrategy = VaultConflictStrategy.pullAndMerge;
  bool _isBusy = false;
  String? _errorMessage;
  String? _pendingRecoveryKey;
  TransferProgress? _activeTransfer;

  AppStage get stage => _stage;
  ThemeMode get themeMode => _themeMode;
  VaultConflictStrategy get conflictStrategy => _conflictStrategy;
  bool get isBusy => _isBusy;
  String? get errorMessage => _errorMessage;
  String? get pendingRecoveryKey => _pendingRecoveryKey;
  TransferProgress? get activeTransfer => _activeTransfer;
  CloudStorageProvider? get storage => _storage;
  VaultManager? get vaultManager => _vaultManager;
  VaultIndex? get currentIndex =>
      (_vaultManager != null && _vaultManager!.isUnlocked)
          ? _vaultManager!.currentIndex
          : null;

  void setThemeMode(ThemeMode mode) {
    _themeMode = mode;
    notifyListeners();
  }

  void setConflictStrategy(VaultConflictStrategy strategy) {
    _conflictStrategy = strategy;
    notifyListeners();
  }

  void clearError() {
    if (_errorMessage != null) {
      _errorMessage = null;
      notifyListeners();
    }
  }

  /// Connects to [provider] and inspects whether a `vault.json` already exists.
  Future<void> connectProvider(CloudStorageProvider provider) async {
    _setBusy(true);
    _errorMessage = null;
    try {
      await provider.connect();
      _storage = provider;
      _vaultManager = VaultManager(
        storage: provider,
        crypto: _crypto,
        conflictStrategy: _conflictStrategy,
      );
      _stage = AppStage.checkingVault;
      notifyListeners();

      final exists = await _vaultManager!.hasExistingVault();
      _stage = exists ? AppStage.unlockVault : AppStage.createVault;
    } catch (e) {
      _errorMessage = e.toString();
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
    _stage = AppStage.unlocked;
    notifyListeners();
  }

  /// Unlocks an existing vault using [masterPassword].
  Future<void> unlockWithPassword(String masterPassword) async {
    final manager = _vaultManager;
    if (manager == null) return;

    _setBusy(true);
    _errorMessage = null;
    try {
      await manager.unlockWithPassword(masterPassword);
      _stage = AppStage.unlocked;
    } on InvalidPasswordException {
      _errorMessage = 'Mot de passe maître incorrect.';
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
    try {
      await manager.unlockWithRecoveryKey(recoveryKey);
      _stage = AppStage.unlocked;
    } on InvalidRecoveryKeyException {
      _errorMessage = 'Clé de récupération invalide ou erronée.';
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _setBusy(false);
    }
  }

  /// Locks the vault, zeros the master key in memory, and wipes any temporary
  /// preview files.
  Future<void> lockVault() async {
    _vaultManager?.lock();
    _pendingRecoveryKey = null;
    _activeTransfer = null;
    await tempCache.wipeAll();
    _stage = _storage != null ? AppStage.unlockVault : AppStage.auth;
    notifyListeners();
  }

  /// Locks the vault and disconnects from the cloud storage provider.
  Future<void> disconnectCloud() async {
    _vaultManager?.lock();
    _pendingRecoveryKey = null;
    _activeTransfer = null;
    await tempCache.wipeAll();
    try {
      await _storage?.disconnect();
    } catch (_) {}
    _vaultManager = null;
    _storage = null;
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
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _setBusy(false);
    }
  }

  Future<void> createFolder({required String name, String? parentId}) async {
    final manager = _vaultManager;
    if (manager == null) return;
    _errorMessage = null;
    try {
      await manager.createFolder(name: name, parentId: parentId);
      notifyListeners();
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
    final manager = _vaultManager;
    if (manager == null) return;
    await manager.renameFolder(folderId: folderId, newName: newName);
    notifyListeners();
  }

  Future<void> deleteFolder(String folderId) async {
    final manager = _vaultManager;
    if (manager == null) return;
    await manager.deleteFolder(folderId);
    notifyListeners();
  }

  Future<void> uploadFile({
    required String name,
    required Stream<List<int>> plaintextStream,
    required int plaintextSize,
    required String mimeType,
    String? folderId,
  }) async {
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
    } finally {
      _activeTransfer = null;
      notifyListeners();
    }
  }

  Future<Uint8List> downloadFileBytes(VaultFileEntry file) async {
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
    final manager = _vaultManager;
    if (manager == null) return;
    await manager.renameFile(fileId: fileId, newName: newName);
    notifyListeners();
  }

  Future<void> moveFile({
    required String fileId,
    required String? targetFolderId,
  }) async {
    final manager = _vaultManager;
    if (manager == null) return;
    await manager.moveFile(fileId: fileId, targetFolderId: targetFolderId);
    notifyListeners();
  }

  Future<void> deleteFile(String fileId) async {
    final manager = _vaultManager;
    if (manager == null) return;
    await manager.deleteFile(fileId);
    notifyListeners();
  }

  void _setBusy(bool value) {
    _isBusy = value;
    notifyListeners();
  }
}
