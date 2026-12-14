// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_hi.dart';
import 'app_localizations_pt.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('de'),
    Locale('en'),
    Locale('es'),
    Locale('fr'),
    Locale('hi'),
    Locale('pt'),
    Locale('zh'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'ZKVdrive'**
  String get appTitle;

  /// No description provided for @checkingVault.
  ///
  /// In en, this message translates to:
  /// **'Checking ZKVdrive_Vault/...'**
  String get checkingVault;

  /// No description provided for @authSubtitle.
  ///
  /// In en, this message translates to:
  /// **'100% zero-knowledge encrypted vault on your own cloud. No backend servers, locally derived keys.'**
  String get authSubtitle;

  /// No description provided for @chooseCloudStorage.
  ///
  /// In en, this message translates to:
  /// **'Choose your cloud storage'**
  String get chooseCloudStorage;

  /// No description provided for @googleDriveSubtitle.
  ///
  /// In en, this message translates to:
  /// **'OAuth 2.0 PKCE • Access restricted to ZKVdrive_Vault/'**
  String get googleDriveSubtitle;

  /// No description provided for @activeBadge.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get activeBadge;

  /// No description provided for @comingSoonBadge.
  ///
  /// In en, this message translates to:
  /// **'Coming Soon'**
  String get comingSoonBadge;

  /// No description provided for @oneDriveSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Personal & business storage'**
  String get oneDriveSubtitle;

  /// No description provided for @dropboxSubtitle.
  ///
  /// In en, this message translates to:
  /// **'End-to-end encrypted sync'**
  String get dropboxSubtitle;

  /// No description provided for @webDavSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Self-hosted WebDAV server'**
  String get webDavSubtitle;

  /// No description provided for @languageLabel.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageLabel;

  /// No description provided for @systemDefaultLanguage.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get systemDefaultLanguage;

  /// No description provided for @createVaultTitle.
  ///
  /// In en, this message translates to:
  /// **'Create Your Vault'**
  String get createVaultTitle;

  /// No description provided for @changeCloud.
  ///
  /// In en, this message translates to:
  /// **'Change cloud'**
  String get changeCloud;

  /// No description provided for @noVaultDetectedTitle.
  ///
  /// In en, this message translates to:
  /// **'No vault detected on this Drive'**
  String get noVaultDetectedTitle;

  /// No description provided for @noVaultDetectedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose a strong master password. It locally derives your Argon2id key and never leaves your device.'**
  String get noVaultDetectedSubtitle;

  /// No description provided for @masterPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Master password'**
  String get masterPasswordLabel;

  /// No description provided for @confirmMasterPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Confirm master password'**
  String get confirmMasterPasswordLabel;

  /// No description provided for @passwordsDoNotMatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match'**
  String get passwordsDoNotMatch;

  /// No description provided for @argon2Moderate.
  ///
  /// In en, this message translates to:
  /// **'Moderate'**
  String get argon2Moderate;

  /// No description provided for @argon2Fast.
  ///
  /// In en, this message translates to:
  /// **'Fast'**
  String get argon2Fast;

  /// No description provided for @generatingArgon2Keys.
  ///
  /// In en, this message translates to:
  /// **'Generating Argon2id keys...'**
  String get generatingArgon2Keys;

  /// No description provided for @createEncryptedVault.
  ///
  /// In en, this message translates to:
  /// **'Create encrypted vault'**
  String get createEncryptedVault;

  /// No description provided for @strengthPrefix.
  ///
  /// In en, this message translates to:
  /// **'Strength: {label}'**
  String strengthPrefix(String label);

  /// No description provided for @strengthWeak.
  ///
  /// In en, this message translates to:
  /// **'Weak'**
  String get strengthWeak;

  /// No description provided for @strengthFair.
  ///
  /// In en, this message translates to:
  /// **'Fair'**
  String get strengthFair;

  /// No description provided for @strengthGood.
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get strengthGood;

  /// No description provided for @strengthExcellent.
  ///
  /// In en, this message translates to:
  /// **'Excellent'**
  String get strengthExcellent;

  /// No description provided for @passwordMinHint.
  ///
  /// In en, this message translates to:
  /// **'Min. 8 chars (12+ recommended)'**
  String get passwordMinHint;

  /// No description provided for @criteriaMinLength.
  ///
  /// In en, this message translates to:
  /// **'12+ chars'**
  String get criteriaMinLength;

  /// No description provided for @criteriaUpperLower.
  ///
  /// In en, this message translates to:
  /// **'Upper/lower'**
  String get criteriaUpperLower;

  /// No description provided for @criteriaDigits.
  ///
  /// In en, this message translates to:
  /// **'Digits'**
  String get criteriaDigits;

  /// No description provided for @criteriaSymbols.
  ///
  /// In en, this message translates to:
  /// **'Symbols'**
  String get criteriaSymbols;

  /// No description provided for @recoveryKeyMandatoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Mandatory Recovery Key'**
  String get recoveryKeyMandatoryTitle;

  /// No description provided for @recoveryKeyWarning.
  ///
  /// In en, this message translates to:
  /// **'ZKVdrive cannot reset your password. Store this recovery key offline (paper or password manager): it will only be shown once.'**
  String get recoveryKeyWarning;

  /// No description provided for @yourRecoveryKeyLabel.
  ///
  /// In en, this message translates to:
  /// **'Your recovery key (256-bit)'**
  String get yourRecoveryKeyLabel;

  /// No description provided for @copyRecoveryKey.
  ///
  /// In en, this message translates to:
  /// **'Copy recovery key'**
  String get copyRecoveryKey;

  /// No description provided for @recoveryKeyCopied.
  ///
  /// In en, this message translates to:
  /// **'Recovery key copied to clipboard'**
  String get recoveryKeyCopied;

  /// No description provided for @recoverySavedCheckbox.
  ///
  /// In en, this message translates to:
  /// **'I have saved my recovery key in a safe place and understand it is required if I forget my password.'**
  String get recoverySavedCheckbox;

  /// No description provided for @enterMyVault.
  ///
  /// In en, this message translates to:
  /// **'Access my vault'**
  String get enterMyVault;

  /// No description provided for @unlockTitle.
  ///
  /// In en, this message translates to:
  /// **'Unlock ZKVdrive'**
  String get unlockTitle;

  /// No description provided for @disconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get disconnect;

  /// No description provided for @vaultLockedTitle.
  ///
  /// In en, this message translates to:
  /// **'Encrypted vault locked'**
  String get vaultLockedTitle;

  /// No description provided for @vaultRecoveryTitle.
  ///
  /// In en, this message translates to:
  /// **'Vault recovery'**
  String get vaultRecoveryTitle;

  /// No description provided for @unlockPasswordSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your master password to decrypt your vault locally.'**
  String get unlockPasswordSubtitle;

  /// No description provided for @unlockRecoverySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your recovery key (4-character groups) to decrypt the master key locally.'**
  String get unlockRecoverySubtitle;

  /// No description provided for @recoveryKeyInputLabel.
  ///
  /// In en, this message translates to:
  /// **'Recovery key (XXXX-XXXX-...)'**
  String get recoveryKeyInputLabel;

  /// No description provided for @decryptingLocally.
  ///
  /// In en, this message translates to:
  /// **'Decrypting locally...'**
  String get decryptingLocally;

  /// No description provided for @unlockButton.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get unlockButton;

  /// No description provided for @unlockWithBiometrics.
  ///
  /// In en, this message translates to:
  /// **'Unlock with biometrics'**
  String get unlockWithBiometrics;

  /// No description provided for @useMasterPassword.
  ///
  /// In en, this message translates to:
  /// **'Use master password'**
  String get useMasterPassword;

  /// No description provided for @forgotPasswordUseRecovery.
  ///
  /// In en, this message translates to:
  /// **'Forgot password? Use recovery key'**
  String get forgotPasswordUseRecovery;

  /// No description provided for @invalidPasswordError.
  ///
  /// In en, this message translates to:
  /// **'Incorrect master password.'**
  String get invalidPasswordError;

  /// No description provided for @invalidRecoveryKeyError.
  ///
  /// In en, this message translates to:
  /// **'Invalid or incorrect recovery key.'**
  String get invalidRecoveryKeyError;

  /// No description provided for @biometricCancelledError.
  ///
  /// In en, this message translates to:
  /// **'Biometric authentication cancelled or key unavailable.'**
  String get biometricCancelledError;

  /// No description provided for @navMyVault.
  ///
  /// In en, this message translates to:
  /// **'My Vault'**
  String get navMyVault;

  /// No description provided for @navRecents.
  ///
  /// In en, this message translates to:
  /// **'Recents'**
  String get navRecents;

  /// No description provided for @navSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// No description provided for @uploadAction.
  ///
  /// In en, this message translates to:
  /// **'Upload'**
  String get uploadAction;

  /// No description provided for @newFolderAction.
  ///
  /// In en, this message translates to:
  /// **'New folder'**
  String get newFolderAction;

  /// No description provided for @newAction.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get newAction;

  /// No description provided for @lockAction.
  ///
  /// In en, this message translates to:
  /// **'Lock'**
  String get lockAction;

  /// No description provided for @syncAction.
  ///
  /// In en, this message translates to:
  /// **'Sync'**
  String get syncAction;

  /// No description provided for @syncedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Vault synced with cloud.'**
  String get syncedSnackbar;

  /// No description provided for @searchPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Search vault (100% local search)...'**
  String get searchPlaceholder;

  /// No description provided for @dropOverlayText.
  ///
  /// In en, this message translates to:
  /// **'Drop files here to encrypt and upload'**
  String get dropOverlayText;

  /// No description provided for @emptySearchTitle.
  ///
  /// In en, this message translates to:
  /// **'No results for \"{query}\"'**
  String emptySearchTitle(String query);

  /// No description provided for @emptySearchSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Search runs locally on your decrypted index.'**
  String get emptySearchSubtitle;

  /// No description provided for @emptyFolderTitle.
  ///
  /// In en, this message translates to:
  /// **'This folder is empty'**
  String get emptyFolderTitle;

  /// No description provided for @emptyFolderSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Drag & drop files here or click Upload.'**
  String get emptyFolderSubtitle;

  /// No description provided for @folderLabel.
  ///
  /// In en, this message translates to:
  /// **'Folder'**
  String get folderLabel;

  /// No description provided for @actionPreview.
  ///
  /// In en, this message translates to:
  /// **'Secure preview'**
  String get actionPreview;

  /// No description provided for @actionDownload.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get actionDownload;

  /// No description provided for @actionRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get actionRename;

  /// No description provided for @actionMove.
  ///
  /// In en, this message translates to:
  /// **'Move'**
  String get actionMove;

  /// No description provided for @actionDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get actionDelete;

  /// No description provided for @cancelAction.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancelAction;

  /// No description provided for @createAction.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get createAction;

  /// No description provided for @saveAction.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get saveAction;

  /// No description provided for @folderNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Folder name'**
  String get folderNameLabel;

  /// No description provided for @folderNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Tax Documents'**
  String get folderNameHint;

  /// No description provided for @newNameLabel.
  ///
  /// In en, this message translates to:
  /// **'New name'**
  String get newNameLabel;

  /// No description provided for @moveToTitle.
  ///
  /// In en, this message translates to:
  /// **'Move \"{name}\" to'**
  String moveToTitle(String name);

  /// No description provided for @vaultRootOption.
  ///
  /// In en, this message translates to:
  /// **'My Vault (root)'**
  String get vaultRootOption;

  /// No description provided for @deleteConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Permanently delete?'**
  String get deleteConfirmTitle;

  /// No description provided for @deleteConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" will be deleted from the encrypted vault and cloud storage.'**
  String deleteConfirmBody(String name);

  /// No description provided for @saveDecryptedTitle.
  ///
  /// In en, this message translates to:
  /// **'Save decrypted file'**
  String get saveDecryptedTitle;

  /// No description provided for @downloadedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Downloaded and decrypted: {name}'**
  String downloadedSnackbar(String name);

  /// No description provided for @transferUploading.
  ///
  /// In en, this message translates to:
  /// **'Encrypting & uploading {name} ({percent}%)'**
  String transferUploading(String name, int percent);

  /// No description provided for @transferDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading & decrypting {name} ({percent}%)'**
  String transferDownloading(String name, int percent);

  /// No description provided for @viewerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Decrypted in memory • Wiped on close'**
  String get viewerSubtitle;

  /// No description provided for @viewerDecrypting.
  ///
  /// In en, this message translates to:
  /// **'Securely decrypting...'**
  String get viewerDecrypting;

  /// No description provided for @viewerError.
  ///
  /// In en, this message translates to:
  /// **'Unable to decrypt preview:\n{error}'**
  String viewerError(String error);

  /// No description provided for @viewerNoPreview.
  ///
  /// In en, this message translates to:
  /// **'Integrated preview is unavailable for this file type ({mimeType}). The file was decrypted and verified ({bytes} bytes).'**
  String viewerNoPreview(String mimeType, int bytes);

  /// No description provided for @viewerSaveToDevice.
  ///
  /// In en, this message translates to:
  /// **'Save to device'**
  String get viewerSaveToDevice;

  /// No description provided for @viewerPdfVerified.
  ///
  /// In en, this message translates to:
  /// **'Verified PDF document • {bytes} bytes'**
  String viewerPdfVerified(int bytes);

  /// No description provided for @viewerPdfTempNote.
  ///
  /// In en, this message translates to:
  /// **'An isolated ephemeral cache file will be overwritten with zeros and deleted immediately upon closing.'**
  String get viewerPdfTempNote;

  /// No description provided for @viewerExportPdf.
  ///
  /// In en, this message translates to:
  /// **'Export decrypted PDF'**
  String get viewerExportPdf;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @biometricToggleTitle.
  ///
  /// In en, this message translates to:
  /// **'Biometric unlock'**
  String get biometricToggleTitle;

  /// No description provided for @biometricToggleSupported.
  ///
  /// In en, this message translates to:
  /// **'Face ID, Touch ID, fingerprint, or Windows Hello. Master key stored exclusively in hardware keychain.'**
  String get biometricToggleSupported;

  /// No description provided for @biometricToggleUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Biometrics not available or not enrolled on this device.'**
  String get biometricToggleUnsupported;

  /// No description provided for @autoLockTitle.
  ///
  /// In en, this message translates to:
  /// **'Auto-lock after inactivity'**
  String get autoLockTitle;

  /// No description provided for @autoLockSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Immediately zeroes the master key in memory and wipes temporary cache.'**
  String get autoLockSubtitle;

  /// No description provided for @autoLockNever.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get autoLockNever;

  /// No description provided for @appearanceTitle.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearanceTitle;

  /// No description provided for @themeAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get themeAuto;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @syncSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Multi-device synchronization'**
  String get syncSettingsTitle;

  /// No description provided for @syncSettingsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Checks remote ETag / modifiedAt of index.enc before every write and auto-refreshes on resume.'**
  String get syncSettingsSubtitle;

  /// No description provided for @syncAutoMerge.
  ///
  /// In en, this message translates to:
  /// **'Auto-merge'**
  String get syncAutoMerge;

  /// No description provided for @syncStrict.
  ///
  /// In en, this message translates to:
  /// **'Strict'**
  String get syncStrict;

  /// No description provided for @vaultIdTitle.
  ///
  /// In en, this message translates to:
  /// **'Vault ID'**
  String get vaultIdTitle;

  /// No description provided for @cryptographyTitle.
  ///
  /// In en, this message translates to:
  /// **'Cryptography'**
  String get cryptographyTitle;

  /// No description provided for @aboutSecurityTitle.
  ///
  /// In en, this message translates to:
  /// **'About & Security'**
  String get aboutSecurityTitle;

  /// No description provided for @aboutSecuritySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Zero-knowledge design, GNU GPLv3 license, and GitHub repository'**
  String get aboutSecuritySubtitle;

  /// No description provided for @lockVaultNow.
  ///
  /// In en, this message translates to:
  /// **'Lock vault now'**
  String get lockVaultNow;

  /// No description provided for @disconnectCloudAccount.
  ///
  /// In en, this message translates to:
  /// **'Disconnect cloud account'**
  String get disconnectCloudAccount;

  /// No description provided for @aboutTagline.
  ///
  /// In en, this message translates to:
  /// **'100% Zero-Knowledge Cloud Vault • Open Source'**
  String get aboutTagline;

  /// No description provided for @aboutZkHeading.
  ///
  /// In en, this message translates to:
  /// **'100% Zero-Knowledge Architecture'**
  String get aboutZkHeading;

  /// No description provided for @aboutZkBullet1.
  ///
  /// In en, this message translates to:
  /// **'No ZKVdrive servers: the app talks directly between your device and your own cloud storage (Google Drive).'**
  String get aboutZkBullet1;

  /// No description provided for @aboutZkBullet2.
  ///
  /// In en, this message translates to:
  /// **'Full client-side encryption: your files, file names, and folder tree are encrypted locally before upload.'**
  String get aboutZkBullet2;

  /// No description provided for @aboutZkBullet3.
  ///
  /// In en, this message translates to:
  /// **'Local Argon2id key derivation: your master password never leaves your device.'**
  String get aboutZkBullet3;

  /// No description provided for @aboutZkBullet4.
  ///
  /// In en, this message translates to:
  /// **'Authenticated XChaCha20-Poly1305 & 64 KiB secretstream via libsodium: confidentiality, integrity, and low RAM footprint.'**
  String get aboutZkBullet4;

  /// No description provided for @aboutZkBullet5.
  ///
  /// In en, this message translates to:
  /// **'Hardware keychain only: when biometrics are enabled, the master key stays inside hardware secure storage and is never written in plaintext to disk.'**
  String get aboutZkBullet5;

  /// No description provided for @aboutLicenseHeading.
  ///
  /// In en, this message translates to:
  /// **'GNU GPLv3 Free Software License'**
  String get aboutLicenseHeading;

  /// No description provided for @aboutLicenseBullet1.
  ///
  /// In en, this message translates to:
  /// **'ZKVdrive is free software distributed under the GNU General Public License v3.0 (GPLv3).'**
  String get aboutLicenseBullet1;

  /// No description provided for @aboutLicenseBullet2.
  ///
  /// In en, this message translates to:
  /// **'The source code is fully auditable, modifiable, and redistributable under GPLv3 terms.'**
  String get aboutLicenseBullet2;

  /// No description provided for @aboutGithubHeading.
  ///
  /// In en, this message translates to:
  /// **'Source Code & Vulnerability Reporting'**
  String get aboutGithubHeading;

  /// No description provided for @aboutOpenGithub.
  ///
  /// In en, this message translates to:
  /// **'Open GitHub Repository'**
  String get aboutOpenGithub;

  /// No description provided for @aboutGithubCopied.
  ///
  /// In en, this message translates to:
  /// **'GitHub link copied to clipboard: https://github.com/TMPJ-eng/ZKVdrive'**
  String get aboutGithubCopied;

  /// No description provided for @googleClientIdMissing.
  ///
  /// In en, this message translates to:
  /// **'Configure GOOGLE_CLIENT_ID via --dart-define=GOOGLE_CLIENT_ID=... to enable Google Drive OAuth PKCE.'**
  String get googleClientIdMissing;

  /// No description provided for @currentVersionLabel.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String currentVersionLabel(String version);

  /// No description provided for @updatesSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Updates'**
  String get updatesSectionTitle;

  /// No description provided for @updatesManualOnlyNote.
  ///
  /// In en, this message translates to:
  /// **'ZKVdrive never checks for updates automatically. Click below to query GitHub Releases on demand.'**
  String get updatesManualOnlyNote;

  /// No description provided for @checkForUpdatesButton.
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get checkForUpdatesButton;

  /// No description provided for @checkingForUpdates.
  ///
  /// In en, this message translates to:
  /// **'Checking GitHub Releases...'**
  String get checkingForUpdates;

  /// No description provided for @updateAvailableMessage.
  ///
  /// In en, this message translates to:
  /// **'A newer version ({version}) is available on GitHub Releases.'**
  String updateAvailableMessage(String version);

  /// No description provided for @downloadUpdateButton.
  ///
  /// In en, this message translates to:
  /// **'Download update'**
  String get downloadUpdateButton;

  /// No description provided for @appUpToDateMessage.
  ///
  /// In en, this message translates to:
  /// **'ZKVdrive is up to date (v{version}).'**
  String appUpToDateMessage(String version);

  /// No description provided for @updateCheckError.
  ///
  /// In en, this message translates to:
  /// **'Unable to check for updates right now. Please check your connection.'**
  String get updateCheckError;

  /// No description provided for @aboutAndUpdatesChip.
  ///
  /// In en, this message translates to:
  /// **'Updates & Info'**
  String get aboutAndUpdatesChip;

  /// No description provided for @savedAccountsHeading.
  ///
  /// In en, this message translates to:
  /// **'Your vaults & accounts'**
  String get savedAccountsHeading;

  /// No description provided for @addAnotherAccountHeading.
  ///
  /// In en, this message translates to:
  /// **'Add another Drive or vault'**
  String get addAnotherAccountHeading;

  /// No description provided for @localVaultTitle.
  ///
  /// In en, this message translates to:
  /// **'Local Encrypted Folder'**
  String get localVaultTitle;

  /// No description provided for @localVaultSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Zero setup • Local disk, external SSD, USB, or iCloud folder'**
  String get localVaultSubtitle;

  /// No description provided for @addGoogleDriveTitle.
  ///
  /// In en, this message translates to:
  /// **'Connect a Google Drive account'**
  String get addGoogleDriveTitle;

  /// No description provided for @accountNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Account name'**
  String get accountNameLabel;

  /// No description provided for @googleClientIdHelper.
  ///
  /// In en, this message translates to:
  /// **'Paste your Google Desktop OAuth Client ID & Client Secret once (saved locally for all your Google Drive accounts). Google requires both for Desktop apps even with PKCE.'**
  String get googleClientIdHelper;

  /// No description provided for @connectGoogleButton.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Google'**
  String get connectGoogleButton;

  /// No description provided for @switchAccountAction.
  ///
  /// In en, this message translates to:
  /// **'Switch account / vault'**
  String get switchAccountAction;

  /// No description provided for @openSetupGuideButton.
  ///
  /// In en, this message translates to:
  /// **'Step-by-step setup guide (2 min)'**
  String get openSetupGuideButton;

  /// No description provided for @googleGuideTitle.
  ///
  /// In en, this message translates to:
  /// **'Google Drive Setup Guide'**
  String get googleGuideTitle;

  /// No description provided for @googleGuideIntro.
  ///
  /// In en, this message translates to:
  /// **'Because ZKVdrive has zero backend servers, you connect directly to Google Drive using your own free Google OAuth Client ID. You only do this once — afterwards you can connect 1, 2, or unlimited Google Drive accounts in one click.'**
  String get googleGuideIntro;

  /// No description provided for @googleGuideStep1Title.
  ///
  /// In en, this message translates to:
  /// **'Create a free Google Cloud project'**
  String get googleGuideStep1Title;

  /// No description provided for @googleGuideStep1Body.
  ///
  /// In en, this message translates to:
  /// **'Open Google Cloud Console, sign in, and create a new project named \"ZKVdrive\" (no credit card required).'**
  String get googleGuideStep1Body;

  /// No description provided for @googleGuideOpenCloudConsole.
  ///
  /// In en, this message translates to:
  /// **'Create project on Google Cloud'**
  String get googleGuideOpenCloudConsole;

  /// No description provided for @googleGuideStep2Title.
  ///
  /// In en, this message translates to:
  /// **'Enable Google Drive API'**
  String get googleGuideStep2Title;

  /// No description provided for @googleGuideStep2Body.
  ///
  /// In en, this message translates to:
  /// **'Inside your ZKVdrive project, open the Google Drive API library page and click \"Enable\".'**
  String get googleGuideStep2Body;

  /// No description provided for @googleGuideOpenDriveApi.
  ///
  /// In en, this message translates to:
  /// **'Open Google Drive API'**
  String get googleGuideOpenDriveApi;

  /// No description provided for @googleGuideStep3Title.
  ///
  /// In en, this message translates to:
  /// **'Configure OAuth Consent Screen'**
  String get googleGuideStep3Title;

  /// No description provided for @googleGuideStep3Body.
  ///
  /// In en, this message translates to:
  /// **'Choose \"External\", enter \"ZKVdrive\" as the app name and your email. Under Scopes, add ONLY the minimal drive.file scope below (so ZKVdrive only sees its own folder). Under Test users, add every Gmail address you want to connect.'**
  String get googleGuideStep3Body;

  /// No description provided for @googleGuideOpenConsentScreen.
  ///
  /// In en, this message translates to:
  /// **'Open OAuth Consent Screen'**
  String get googleGuideOpenConsentScreen;

  /// No description provided for @copyScopeTooltip.
  ///
  /// In en, this message translates to:
  /// **'Copy scope URL'**
  String get copyScopeTooltip;

  /// No description provided for @googleGuideStep4Title.
  ///
  /// In en, this message translates to:
  /// **'Create a Desktop OAuth Client ID'**
  String get googleGuideStep4Title;

  /// No description provided for @googleGuideStep4Body.
  ///
  /// In en, this message translates to:
  /// **'Go to Credentials → \"Create Credentials\" → \"OAuth client ID\" → Application type: \"Desktop app\". Copy BOTH the Client ID (ending in .apps.googleusercontent.com) AND the Client Secret (starting with GOCSPX-): Google requires both on Desktop apps even when using PKCE.'**
  String get googleGuideStep4Body;

  /// No description provided for @googleGuideOpenCredentials.
  ///
  /// In en, this message translates to:
  /// **'Open Credentials page'**
  String get googleGuideOpenCredentials;

  /// No description provided for @googleGuideStep5Title.
  ///
  /// In en, this message translates to:
  /// **'Paste your Client ID & Secret once'**
  String get googleGuideStep5Title;

  /// No description provided for @googleGuideStep5Body.
  ///
  /// In en, this message translates to:
  /// **'Paste both values below and tap Save & Continue. They are stored locally on your device and reused for all your Google Drive accounts.'**
  String get googleGuideStep5Body;

  /// No description provided for @googleGuideSaveAndContinue.
  ///
  /// In en, this message translates to:
  /// **'Save & Continue'**
  String get googleGuideSaveAndContinue;

  /// No description provided for @downloadAndInstallButton.
  ///
  /// In en, this message translates to:
  /// **'Download & install'**
  String get downloadAndInstallButton;

  /// No description provided for @openOnGithubButton.
  ///
  /// In en, this message translates to:
  /// **'Open on GitHub'**
  String get openOnGithubButton;

  /// No description provided for @downloadingUpdateProgress.
  ///
  /// In en, this message translates to:
  /// **'Downloading {percent}%...'**
  String downloadingUpdateProgress(int percent);

  /// No description provided for @verifyingUpdateChecksum.
  ///
  /// In en, this message translates to:
  /// **'Verifying SHA-256 checksum...'**
  String get verifyingUpdateChecksum;

  /// No description provided for @updateReadyInstalled.
  ///
  /// In en, this message translates to:
  /// **'Update verified (SHA-256 OK) and opened. Follow the installer to replace ZKVdrive — your vaults and settings stay intact.'**
  String get updateReadyInstalled;

  /// No description provided for @updateOpenInstallerAgain.
  ///
  /// In en, this message translates to:
  /// **'Open installer again'**
  String get updateOpenInstallerAgain;

  /// No description provided for @updateDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Update download or SHA-256 verification failed: {error}'**
  String updateDownloadFailed(String error);

  /// No description provided for @googleClientSecretLabel.
  ///
  /// In en, this message translates to:
  /// **'Google OAuth Client Secret (Desktop)'**
  String get googleClientSecretLabel;

  /// No description provided for @googleGuideTestUsersWarning.
  ///
  /// In en, this message translates to:
  /// **'Important: under Audience → Test users, you MUST add every Gmail address you want to connect, otherwise Google will block sign-in (Error 403: access_denied).'**
  String get googleGuideTestUsersWarning;

  /// No description provided for @uploadFolderAction.
  ///
  /// In en, this message translates to:
  /// **'Upload folder'**
  String get uploadFolderAction;

  /// No description provided for @restartToUpdateButton.
  ///
  /// In en, this message translates to:
  /// **'Restart to update'**
  String get restartToUpdateButton;

  /// No description provided for @updateReadyToRestart.
  ///
  /// In en, this message translates to:
  /// **'Update {version} is verified (SHA-256 OK) and ready. Click Restart to apply it automatically — your vaults and settings stay intact.'**
  String updateReadyToRestart(String version);

  /// No description provided for @preparingUpdateInstall.
  ///
  /// In en, this message translates to:
  /// **'Preparing update...'**
  String get preparingUpdateInstall;

  /// No description provided for @foldersSectionLabel.
  ///
  /// In en, this message translates to:
  /// **'Folders'**
  String get foldersSectionLabel;

  /// No description provided for @filesSectionLabel.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get filesSectionLabel;

  /// No description provided for @gridViewTooltip.
  ///
  /// In en, this message translates to:
  /// **'Grid view'**
  String get gridViewTooltip;

  /// No description provided for @listViewTooltip.
  ///
  /// In en, this message translates to:
  /// **'List view'**
  String get listViewTooltip;

  /// No description provided for @storageUsedLabel.
  ///
  /// In en, this message translates to:
  /// **'{count} encrypted files • {size}'**
  String storageUsedLabel(int count, String size);

  /// No description provided for @multiSyncAction.
  ///
  /// In en, this message translates to:
  /// **'Sync to other vaults'**
  String get multiSyncAction;

  /// No description provided for @multiSyncDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Mirror to other vaults'**
  String get multiSyncDialogTitle;

  /// No description provided for @multiSyncDialogSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Select one or more vaults (Google Drive, Local SSD, etc.) to copy and re-encrypt this content into. Already-identical files are skipped.'**
  String get multiSyncDialogSubtitle;

  /// No description provided for @multiSyncNoOtherVaults.
  ///
  /// In en, this message translates to:
  /// **'Add another Google Drive or Local Vault first to mirror folders across multiple drives.'**
  String get multiSyncNoOtherVaults;

  /// No description provided for @multiSyncLockedHint.
  ///
  /// In en, this message translates to:
  /// **'Unlock this vault once in this session to select it'**
  String get multiSyncLockedHint;

  /// No description provided for @multiSyncStartButton.
  ///
  /// In en, this message translates to:
  /// **'Sync now ({count})'**
  String multiSyncStartButton(int count);

  /// No description provided for @multiSyncDoneSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Mirrored {copied} file(s) to {vaults} vault(s) ({skipped} already up to date).'**
  String multiSyncDoneSnackbar(int copied, int vaults, int skipped);

  /// No description provided for @autoMirrorSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Automatic multi-vault backup'**
  String get autoMirrorSectionTitle;

  /// No description provided for @autoMirrorSectionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Every new file or folder added to this vault is automatically copied and re-encrypted into the enabled backup vaults with their own master keys (deletions are never propagated).'**
  String get autoMirrorSectionSubtitle;

  /// No description provided for @autoMirrorToggleInDialog.
  ///
  /// In en, this message translates to:
  /// **'Also mirror all future files automatically to these vaults'**
  String get autoMirrorToggleInDialog;

  /// No description provided for @autoMirrorActiveBadge.
  ///
  /// In en, this message translates to:
  /// **'Auto-backup active ({count})'**
  String autoMirrorActiveBadge(int count);

  /// No description provided for @securityModeTitle.
  ///
  /// In en, this message translates to:
  /// **'Security mode'**
  String get securityModeTitle;

  /// No description provided for @securityModeChillLabel.
  ///
  /// In en, this message translates to:
  /// **'Chill (Everyday)'**
  String get securityModeChillLabel;

  /// No description provided for @securityModeUltraLabel.
  ///
  /// In en, this message translates to:
  /// **'Ultra-Secure'**
  String get securityModeUltraLabel;

  /// No description provided for @securityModeChillDesc.
  ///
  /// In en, this message translates to:
  /// **'100% encrypted on Google Drive, but opens straight to your files on this device without re-typing your master password every time (auto-lock off).'**
  String get securityModeChillDesc;

  /// No description provided for @securityModeUltraDesc.
  ///
  /// In en, this message translates to:
  /// **'Maximum security: never remembers your key on this device, asks for your master password on every open, and auto-locks after inactivity.'**
  String get securityModeUltraDesc;

  /// No description provided for @rememberOnThisDeviceLabel.
  ///
  /// In en, this message translates to:
  /// **'Stay unlocked on this device (Chill mode)'**
  String get rememberOnThisDeviceLabel;

  /// No description provided for @addWebDavTitle.
  ///
  /// In en, this message translates to:
  /// **'Connect WebDAV / Nextcloud'**
  String get addWebDavTitle;

  /// No description provided for @webDavUrlLabel.
  ///
  /// In en, this message translates to:
  /// **'Server URL (HTTPS)'**
  String get webDavUrlLabel;

  /// No description provided for @webDavUsernameLabel.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get webDavUsernameLabel;

  /// No description provided for @webDavPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Password or app password'**
  String get webDavPasswordLabel;

  /// No description provided for @webDavHelper.
  ///
  /// In en, this message translates to:
  /// **'Works with Nextcloud (/remote.php/dav/files/user/), ownCloud, Synology NAS, kDrive, Koofr, Hetzner Storage Box, or any WebDAV server. Password is stored securely in your OS keychain.'**
  String get webDavHelper;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'ar',
    'de',
    'en',
    'es',
    'fr',
    'hi',
    'pt',
    'zh',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fr':
      return AppLocalizationsFr();
    case 'hi':
      return AppLocalizationsHi();
    case 'pt':
      return AppLocalizationsPt();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
