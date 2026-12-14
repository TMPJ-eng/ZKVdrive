// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'ZKVdrive';

  @override
  String get checkingVault => 'Checking ZKVdrive_Vault/...';

  @override
  String get authSubtitle =>
      '100% zero-knowledge encrypted vault on your own cloud. No backend servers, locally derived keys.';

  @override
  String get chooseCloudStorage => 'Choose your cloud storage';

  @override
  String get googleDriveSubtitle =>
      'OAuth 2.0 PKCE • Access restricted to ZKVdrive_Vault/';

  @override
  String get activeBadge => 'Active';

  @override
  String get comingSoonBadge => 'Coming Soon';

  @override
  String get oneDriveSubtitle => 'Personal & business storage';

  @override
  String get dropboxSubtitle => 'End-to-end encrypted sync';

  @override
  String get webDavSubtitle => 'Self-hosted WebDAV server';

  @override
  String get languageLabel => 'Language';

  @override
  String get systemDefaultLanguage => 'System default';

  @override
  String get createVaultTitle => 'Create Your Vault';

  @override
  String get changeCloud => 'Change cloud';

  @override
  String get noVaultDetectedTitle => 'No vault detected on this Drive';

  @override
  String get noVaultDetectedSubtitle =>
      'Choose a strong master password. It locally derives your Argon2id key and never leaves your device.';

  @override
  String get masterPasswordLabel => 'Master password';

  @override
  String get confirmMasterPasswordLabel => 'Confirm master password';

  @override
  String get passwordsDoNotMatch => 'Passwords do not match';

  @override
  String get argon2Moderate => 'Moderate';

  @override
  String get argon2Fast => 'Fast';

  @override
  String get generatingArgon2Keys => 'Generating Argon2id keys...';

  @override
  String get createEncryptedVault => 'Create encrypted vault';

  @override
  String strengthPrefix(String label) {
    return 'Strength: $label';
  }

  @override
  String get strengthWeak => 'Weak';

  @override
  String get strengthFair => 'Fair';

  @override
  String get strengthGood => 'Good';

  @override
  String get strengthExcellent => 'Excellent';

  @override
  String get passwordMinHint => 'Min. 8 chars (12+ recommended)';

  @override
  String get criteriaMinLength => '12+ chars';

  @override
  String get criteriaUpperLower => 'Upper/lower';

  @override
  String get criteriaDigits => 'Digits';

  @override
  String get criteriaSymbols => 'Symbols';

  @override
  String get recoveryKeyMandatoryTitle => 'Mandatory Recovery Key';

  @override
  String get recoveryKeyWarning =>
      'ZKVdrive cannot reset your password. Store this recovery key offline (paper or password manager): it will only be shown once.';

  @override
  String get yourRecoveryKeyLabel => 'Your recovery key (256-bit)';

  @override
  String get copyRecoveryKey => 'Copy recovery key';

  @override
  String get recoveryKeyCopied => 'Recovery key copied to clipboard';

  @override
  String get recoverySavedCheckbox =>
      'I have saved my recovery key in a safe place and understand it is required if I forget my password.';

  @override
  String get enterMyVault => 'Access my vault';

  @override
  String get unlockTitle => 'Unlock ZKVdrive';

  @override
  String get disconnect => 'Disconnect';

  @override
  String get vaultLockedTitle => 'Encrypted vault locked';

  @override
  String get vaultRecoveryTitle => 'Vault recovery';

  @override
  String get unlockPasswordSubtitle =>
      'Enter your master password to decrypt your vault locally.';

  @override
  String get unlockRecoverySubtitle =>
      'Enter your recovery key (4-character groups) to decrypt the master key locally.';

  @override
  String get recoveryKeyInputLabel => 'Recovery key (XXXX-XXXX-...)';

  @override
  String get decryptingLocally => 'Decrypting locally...';

  @override
  String get unlockButton => 'Unlock';

  @override
  String get unlockWithBiometrics => 'Unlock with biometrics';

  @override
  String get useMasterPassword => 'Use master password';

  @override
  String get forgotPasswordUseRecovery => 'Forgot password? Use recovery key';

  @override
  String get invalidPasswordError => 'Incorrect master password.';

  @override
  String get invalidRecoveryKeyError => 'Invalid or incorrect recovery key.';

  @override
  String get biometricCancelledError =>
      'Biometric authentication cancelled or key unavailable.';

  @override
  String get navMyVault => 'My Vault';

  @override
  String get navRecents => 'Recents';

  @override
  String get navSettings => 'Settings';

  @override
  String get uploadAction => 'Upload';

  @override
  String get newFolderAction => 'New folder';

  @override
  String get newAction => 'New';

  @override
  String get lockAction => 'Lock';

  @override
  String get syncAction => 'Sync';

  @override
  String get syncedSnackbar => 'Vault synced with cloud.';

  @override
  String get searchPlaceholder => 'Search vault (100% local search)...';

  @override
  String get dropOverlayText => 'Drop files here to encrypt and upload';

  @override
  String emptySearchTitle(String query) {
    return 'No results for \"$query\"';
  }

  @override
  String get emptySearchSubtitle =>
      'Search runs locally on your decrypted index.';

  @override
  String get emptyFolderTitle => 'This folder is empty';

  @override
  String get emptyFolderSubtitle => 'Drag & drop files here or click Upload.';

  @override
  String get folderLabel => 'Folder';

  @override
  String get actionPreview => 'Secure preview';

  @override
  String get actionDownload => 'Download';

  @override
  String get actionRename => 'Rename';

  @override
  String get actionMove => 'Move';

  @override
  String get actionDelete => 'Delete';

  @override
  String get cancelAction => 'Cancel';

  @override
  String get createAction => 'Create';

  @override
  String get saveAction => 'Save';

  @override
  String get folderNameLabel => 'Folder name';

  @override
  String get folderNameHint => 'e.g. Tax Documents';

  @override
  String get newNameLabel => 'New name';

  @override
  String moveToTitle(String name) {
    return 'Move \"$name\" to';
  }

  @override
  String get vaultRootOption => 'My Vault (root)';

  @override
  String get deleteConfirmTitle => 'Permanently delete?';

  @override
  String deleteConfirmBody(String name) {
    return '\"$name\" will be deleted from the encrypted vault and cloud storage.';
  }

  @override
  String get saveDecryptedTitle => 'Save decrypted file';

  @override
  String downloadedSnackbar(String name) {
    return 'Downloaded and decrypted: $name';
  }

  @override
  String transferUploading(String name, int percent) {
    return 'Encrypting & uploading $name ($percent%)';
  }

  @override
  String transferDownloading(String name, int percent) {
    return 'Downloading & decrypting $name ($percent%)';
  }

  @override
  String get viewerSubtitle => 'Decrypted in memory • Wiped on close';

  @override
  String get viewerDecrypting => 'Securely decrypting...';

  @override
  String viewerError(String error) {
    return 'Unable to decrypt preview:\n$error';
  }

  @override
  String viewerNoPreview(String mimeType, int bytes) {
    return 'Integrated preview is unavailable for this file type ($mimeType). The file was decrypted and verified ($bytes bytes).';
  }

  @override
  String get viewerSaveToDevice => 'Save to device';

  @override
  String viewerPdfVerified(int bytes) {
    return 'Verified PDF document • $bytes bytes';
  }

  @override
  String get viewerPdfTempNote =>
      'An isolated ephemeral cache file will be overwritten with zeros and deleted immediately upon closing.';

  @override
  String get viewerExportPdf => 'Export decrypted PDF';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get biometricToggleTitle => 'Biometric unlock';

  @override
  String get biometricToggleSupported =>
      'Face ID, Touch ID, fingerprint, or Windows Hello. Master key stored exclusively in hardware keychain.';

  @override
  String get biometricToggleUnsupported =>
      'Biometrics not available or not enrolled on this device.';

  @override
  String get autoLockTitle => 'Auto-lock after inactivity';

  @override
  String get autoLockSubtitle =>
      'Immediately zeroes the master key in memory and wipes temporary cache.';

  @override
  String get autoLockNever => 'Never';

  @override
  String get appearanceTitle => 'Appearance';

  @override
  String get themeAuto => 'Auto';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get syncSettingsTitle => 'Multi-device synchronization';

  @override
  String get syncSettingsSubtitle =>
      'Checks remote ETag / modifiedAt of index.enc before every write and auto-refreshes on resume.';

  @override
  String get syncAutoMerge => 'Auto-merge';

  @override
  String get syncStrict => 'Strict';

  @override
  String get vaultIdTitle => 'Vault ID';

  @override
  String get cryptographyTitle => 'Cryptography';

  @override
  String get aboutSecurityTitle => 'About & Security';

  @override
  String get aboutSecuritySubtitle =>
      'Zero-knowledge design, GNU GPLv3 license, and GitHub repository';

  @override
  String get lockVaultNow => 'Lock vault now';

  @override
  String get disconnectCloudAccount => 'Disconnect cloud account';

  @override
  String get aboutTagline => '100% Zero-Knowledge Cloud Vault • Open Source';

  @override
  String get aboutZkHeading => '100% Zero-Knowledge Architecture';

  @override
  String get aboutZkBullet1 =>
      'No ZKVdrive servers: the app talks directly between your device and your own cloud storage (Google Drive).';

  @override
  String get aboutZkBullet2 =>
      'Full client-side encryption: your files, file names, and folder tree are encrypted locally before upload.';

  @override
  String get aboutZkBullet3 =>
      'Local Argon2id key derivation: your master password never leaves your device.';

  @override
  String get aboutZkBullet4 =>
      'Authenticated XChaCha20-Poly1305 & 64 KiB secretstream via libsodium: confidentiality, integrity, and low RAM footprint.';

  @override
  String get aboutZkBullet5 =>
      'Hardware keychain only: when biometrics are enabled, the master key stays inside hardware secure storage and is never written in plaintext to disk.';

  @override
  String get aboutLicenseHeading => 'GNU GPLv3 Free Software License';

  @override
  String get aboutLicenseBullet1 =>
      'ZKVdrive is free software distributed under the GNU General Public License v3.0 (GPLv3).';

  @override
  String get aboutLicenseBullet2 =>
      'The source code is fully auditable, modifiable, and redistributable under GPLv3 terms.';

  @override
  String get aboutGithubHeading => 'Source Code & Vulnerability Reporting';

  @override
  String get aboutOpenGithub => 'Open GitHub Repository';

  @override
  String get aboutGithubCopied =>
      'GitHub link copied to clipboard: https://github.com/TMPJ-eng/ZKVdrive';

  @override
  String get googleClientIdMissing =>
      'Configure GOOGLE_CLIENT_ID via --dart-define=GOOGLE_CLIENT_ID=... to enable Google Drive OAuth PKCE.';

  @override
  String currentVersionLabel(String version) {
    return 'Version $version';
  }

  @override
  String get updatesSectionTitle => 'Updates';

  @override
  String get updatesManualOnlyNote =>
      'ZKVdrive never checks for updates automatically. Click below to query GitHub Releases on demand.';

  @override
  String get checkForUpdatesButton => 'Check for updates';

  @override
  String get checkingForUpdates => 'Checking GitHub Releases...';

  @override
  String updateAvailableMessage(String version) {
    return 'A newer version ($version) is available on GitHub Releases.';
  }

  @override
  String get downloadUpdateButton => 'Download update';

  @override
  String appUpToDateMessage(String version) {
    return 'ZKVdrive is up to date (v$version).';
  }

  @override
  String get updateCheckError =>
      'Unable to check for updates right now. Please check your connection.';

  @override
  String get aboutAndUpdatesChip => 'Updates & Info';

  @override
  String get savedAccountsHeading => 'Your vaults & accounts';

  @override
  String get addAnotherAccountHeading => 'Add another Drive or vault';

  @override
  String get localVaultTitle => 'Local Encrypted Folder';

  @override
  String get localVaultSubtitle =>
      'Zero setup • Local disk, external SSD, USB, or iCloud folder';

  @override
  String get addGoogleDriveTitle => 'Connect a Google Drive account';

  @override
  String get accountNameLabel => 'Account name';

  @override
  String get googleClientIdHelper =>
      'Paste your Google Desktop OAuth Client ID & Client Secret once (saved locally for all your Google Drive accounts). Google requires both for Desktop apps even with PKCE.';

  @override
  String get connectGoogleButton => 'Sign in with Google';

  @override
  String get switchAccountAction => 'Switch account / vault';

  @override
  String get openSetupGuideButton => 'Step-by-step setup guide (2 min)';

  @override
  String get googleGuideTitle => 'Google Drive Setup Guide';

  @override
  String get googleGuideIntro =>
      'Because ZKVdrive has zero backend servers, you connect directly to Google Drive using your own free Google OAuth Client ID. You only do this once — afterwards you can connect 1, 2, or unlimited Google Drive accounts in one click.';

  @override
  String get googleGuideStep1Title => 'Create a free Google Cloud project';

  @override
  String get googleGuideStep1Body =>
      'Open Google Cloud Console, sign in, and create a new project named \"ZKVdrive\" (no credit card required).';

  @override
  String get googleGuideOpenCloudConsole => 'Create project on Google Cloud';

  @override
  String get googleGuideStep2Title => 'Enable Google Drive API';

  @override
  String get googleGuideStep2Body =>
      'Inside your ZKVdrive project, open the Google Drive API library page and click \"Enable\".';

  @override
  String get googleGuideOpenDriveApi => 'Open Google Drive API';

  @override
  String get googleGuideStep3Title => 'Configure OAuth Consent Screen';

  @override
  String get googleGuideStep3Body =>
      'Choose \"External\", enter \"ZKVdrive\" as the app name and your email. Under Scopes, add ONLY the minimal drive.file scope below (so ZKVdrive only sees its own folder). Under Test users, add every Gmail address you want to connect.';

  @override
  String get googleGuideOpenConsentScreen => 'Open OAuth Consent Screen';

  @override
  String get copyScopeTooltip => 'Copy scope URL';

  @override
  String get googleGuideStep4Title => 'Create a Desktop OAuth Client ID';

  @override
  String get googleGuideStep4Body =>
      'Go to Credentials → \"Create Credentials\" → \"OAuth client ID\" → Application type: \"Desktop app\". Copy BOTH the Client ID (ending in .apps.googleusercontent.com) AND the Client Secret (starting with GOCSPX-): Google requires both on Desktop apps even when using PKCE.';

  @override
  String get googleGuideOpenCredentials => 'Open Credentials page';

  @override
  String get googleGuideStep5Title => 'Paste your Client ID & Secret once';

  @override
  String get googleGuideStep5Body =>
      'Paste both values below and tap Save & Continue. They are stored locally on your device and reused for all your Google Drive accounts.';

  @override
  String get googleGuideSaveAndContinue => 'Save & Continue';

  @override
  String get downloadAndInstallButton => 'Download & install';

  @override
  String get openOnGithubButton => 'Open on GitHub';

  @override
  String downloadingUpdateProgress(int percent) {
    return 'Downloading $percent%...';
  }

  @override
  String get verifyingUpdateChecksum => 'Verifying SHA-256 checksum...';

  @override
  String get updateReadyInstalled =>
      'Update verified (SHA-256 OK) and opened. Follow the installer to replace ZKVdrive — your vaults and settings stay intact.';

  @override
  String get updateOpenInstallerAgain => 'Open installer again';

  @override
  String updateDownloadFailed(String error) {
    return 'Update download or SHA-256 verification failed: $error';
  }

  @override
  String get googleClientSecretLabel => 'Google OAuth Client Secret (Desktop)';

  @override
  String get googleGuideTestUsersWarning =>
      'Important: under Audience → Test users, you MUST add every Gmail address you want to connect, otherwise Google will block sign-in (Error 403: access_denied).';

  @override
  String get uploadFolderAction => 'Upload folder';

  @override
  String get restartToUpdateButton => 'Restart to update';

  @override
  String updateReadyToRestart(String version) {
    return 'Update $version is verified (SHA-256 OK) and ready. Click Restart to apply it automatically — your vaults and settings stay intact.';
  }

  @override
  String get preparingUpdateInstall => 'Preparing update...';

  @override
  String get foldersSectionLabel => 'Folders';

  @override
  String get filesSectionLabel => 'Files';

  @override
  String get gridViewTooltip => 'Grid view';

  @override
  String get listViewTooltip => 'List view';

  @override
  String storageUsedLabel(int count, String size) {
    return '$count encrypted files • $size';
  }

  @override
  String get multiSyncAction => 'Sync to other vaults';

  @override
  String get multiSyncDialogTitle => 'Mirror to other vaults';

  @override
  String get multiSyncDialogSubtitle =>
      'Select one or more vaults (Google Drive, Local SSD, etc.) to copy and re-encrypt this content into. Already-identical files are skipped.';

  @override
  String get multiSyncNoOtherVaults =>
      'Add another Google Drive or Local Vault first to mirror folders across multiple drives.';

  @override
  String get multiSyncLockedHint =>
      'Unlock this vault once in this session to select it';

  @override
  String multiSyncStartButton(int count) {
    return 'Sync now ($count)';
  }

  @override
  String multiSyncDoneSnackbar(int copied, int vaults, int skipped) {
    return 'Mirrored $copied file(s) to $vaults vault(s) ($skipped already up to date).';
  }

  @override
  String get autoMirrorSectionTitle => 'Automatic multi-vault backup';

  @override
  String get autoMirrorSectionSubtitle =>
      'Every new file or folder added to this vault is automatically copied and re-encrypted into the enabled backup vaults with their own master keys (deletions are never propagated).';

  @override
  String get autoMirrorToggleInDialog =>
      'Also mirror all future files automatically to these vaults';

  @override
  String autoMirrorActiveBadge(int count) {
    return 'Auto-backup active ($count)';
  }

  @override
  String get securityModeTitle => 'Security mode';

  @override
  String get securityModeChillLabel => 'Chill (Everyday)';

  @override
  String get securityModeUltraLabel => 'Ultra-Secure';

  @override
  String get securityModeChillDesc =>
      '100% encrypted on Google Drive, but opens straight to your files on this device without re-typing your master password every time (auto-lock off).';

  @override
  String get securityModeUltraDesc =>
      'Maximum security: never remembers your key on this device, asks for your master password on every open, and auto-locks after inactivity.';

  @override
  String get rememberOnThisDeviceLabel =>
      'Stay unlocked on this device (Chill mode)';

  @override
  String get addWebDavTitle => 'Connect WebDAV / Nextcloud';

  @override
  String get webDavUrlLabel => 'Server URL (HTTPS)';

  @override
  String get webDavUsernameLabel => 'Username';

  @override
  String get webDavPasswordLabel => 'Password or app password';

  @override
  String get webDavHelper =>
      'Works with Nextcloud (/remote.php/dav/files/user/), ownCloud, Synology NAS, kDrive, Koofr, Hetzner Storage Box, or any WebDAV server. Password is stored securely in your OS keychain.';
}
