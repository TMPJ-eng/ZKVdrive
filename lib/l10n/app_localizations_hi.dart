// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hindi (`hi`).
class AppLocalizationsHi extends AppLocalizations {
  AppLocalizationsHi([String locale = 'hi']) : super(locale);

  @override
  String get appTitle => 'ZKVdrive';

  @override
  String get checkingVault => 'ZKVdrive_Vault/ की जाँच की जा रही है...';

  @override
  String get authSubtitle =>
      'आपके अपने क्लाउड पर 100% ज़ीरो-नॉलेज एन्क्रिप्टेड वॉल्ट। कोई मध्यस्थ सर्वर नहीं, कुंजियाँ स्थानीय रूप से बनती हैं।';

  @override
  String get chooseCloudStorage => 'अपना क्लाउड स्टोरेज चुनें';

  @override
  String get googleDriveSubtitle =>
      'OAuth 2.0 PKCE • केवल ZKVdrive_Vault/ तक सीमित पहुँच';

  @override
  String get activeBadge => 'सक्रिय';

  @override
  String get comingSoonBadge => 'जल्द आ रहा है';

  @override
  String get oneDriveSubtitle => 'व्यक्तिगत और व्यावसायिक स्टोरेज';

  @override
  String get dropboxSubtitle => 'एंड-टू-एंड एन्क्रिप्टेड सिंक';

  @override
  String get webDavSubtitle => 'सेल्फ-होस्टेड WebDAV सर्वर';

  @override
  String get languageLabel => 'भाषा';

  @override
  String get systemDefaultLanguage => 'सिस्टम भाषा';

  @override
  String get createVaultTitle => 'अपना वॉल्ट बनाएँ';

  @override
  String get changeCloud => 'क्लाउड बदलें';

  @override
  String get noVaultDetectedTitle => 'इस Drive पर कोई वॉल्ट नहीं मिला';

  @override
  String get noVaultDetectedSubtitle =>
      'एक मजबूत मास्टर पासवर्ड चुनें। यह स्थानीय रूप से Argon2id कुंजी बनाता है और कभी डिवाइस से बाहर नहीं जाता।';

  @override
  String get masterPasswordLabel => 'मास्टर पासवर्ड';

  @override
  String get confirmMasterPasswordLabel => 'मास्टर पासवर्ड की पुष्टि करें';

  @override
  String get passwordsDoNotMatch => 'पासवर्ड मेल नहीं खाते';

  @override
  String get argon2Moderate => 'मध्यम';

  @override
  String get argon2Fast => 'तेज़';

  @override
  String get generatingArgon2Keys => 'Argon2id कुंजियाँ बनाई जा रही हैं...';

  @override
  String get createEncryptedVault => 'एन्क्रिप्टेड वॉल्ट बनाएँ';

  @override
  String strengthPrefix(String label) {
    return 'मजबूती: $label';
  }

  @override
  String get strengthWeak => 'कमज़ोर';

  @override
  String get strengthFair => 'सामान्य';

  @override
  String get strengthGood => 'अच्छा';

  @override
  String get strengthExcellent => 'उत्कृष्ट';

  @override
  String get passwordMinHint => 'न्यूनतम 8 अक्षर (12+ अनुशंसित)';

  @override
  String get criteriaMinLength => '12+ अक्षर';

  @override
  String get criteriaUpperLower => 'बड़े/छोटे अक्षर';

  @override
  String get criteriaDigits => 'अंक';

  @override
  String get criteriaSymbols => 'प्रतीक';

  @override
  String get recoveryKeyMandatoryTitle => 'अनिवार्य रिकवरी कुंजी';

  @override
  String get recoveryKeyWarning =>
      'ZKVdrive आपका पासवर्ड रीसेट नहीं कर सकता। इस रिकवरी कुंजी को ऑफ़लाइन सहेजें (कागज़ या पासवर्ड मैनेजर में): यह केवल एक बार दिखाई जाएगी।';

  @override
  String get yourRecoveryKeyLabel => 'आपकी रिकवरी कुंजी (256-बिट)';

  @override
  String get copyRecoveryKey => 'रिकवरी कुंजी कॉपी करें';

  @override
  String get recoveryKeyCopied => 'रिकवरी कुंजी क्लिपबोर्ड पर कॉपी हो गई';

  @override
  String get recoverySavedCheckbox =>
      'मैंने अपनी रिकवरी कुंजी सुरक्षित स्थान पर सहेज ली है और समझता हूँ कि पासवर्ड भूलने पर यह आवश्यक है।';

  @override
  String get enterMyVault => 'मेरे वॉल्ट में जाएँ';

  @override
  String get unlockTitle => 'ZKVdrive अनलॉक करें';

  @override
  String get disconnect => 'डिस्कनेक्ट करें';

  @override
  String get vaultLockedTitle => 'एन्क्रिप्टेड वॉल्ट लॉक है';

  @override
  String get vaultRecoveryTitle => 'वॉल्ट रिकवरी';

  @override
  String get unlockPasswordSubtitle =>
      'अपना वॉल्ट स्थानीय रूप से डिक्रिप्ट करने के लिए मास्टर पासवर्ड दर्ज करें।';

  @override
  String get unlockRecoverySubtitle =>
      'मास्टर कुंजी को स्थानीय रूप से डिक्रिप्ट करने के लिए रिकवरी कुंजी (4-अक्षर समूह) दर्ज करें।';

  @override
  String get recoveryKeyInputLabel => 'रिकवरी कुंजी (XXXX-XXXX-...)';

  @override
  String get decryptingLocally => 'स्थानीय रूप से डिक्रिप्ट हो रहा है...';

  @override
  String get unlockButton => 'अनलॉक करें';

  @override
  String get unlockWithBiometrics => 'बायोमेट्रिक्स से अनलॉक करें';

  @override
  String get useMasterPassword => 'मास्टर पासवर्ड उपयोग करें';

  @override
  String get forgotPasswordUseRecovery =>
      'पासवर्ड भूल गए? रिकवरी कुंजी का उपयोग करें';

  @override
  String get invalidPasswordError => 'गलत मास्टर पासवर्ड।';

  @override
  String get invalidRecoveryKeyError => 'अमान्य या गलत रिकवरी कुंजी।';

  @override
  String get biometricCancelledError =>
      'बायोमेट्रिक प्रमाणीकरण रद्द किया गया या कुंजी उपलब्ध नहीं है।';

  @override
  String get navMyVault => 'मेरा वॉल्ट';

  @override
  String get navRecents => 'हालिया';

  @override
  String get navSettings => 'सेटिंग्स';

  @override
  String get uploadAction => 'अपलोड करें';

  @override
  String get newFolderAction => 'नया फ़ोल्डर';

  @override
  String get newAction => 'नया';

  @override
  String get lockAction => 'लॉक करें';

  @override
  String get syncAction => 'सिंक करें';

  @override
  String get syncedSnackbar => 'वॉल्ट क्लाउड के साथ सिंक हो गया।';

  @override
  String get searchPlaceholder => 'वॉल्ट में खोजें (100% स्थानीय)...';

  @override
  String get dropOverlayText =>
      'एन्क्रिप्ट और अपलोड करने के लिए फ़ाइलें यहाँ छोड़ें';

  @override
  String emptySearchTitle(String query) {
    return '\"$query\" के लिए कोई परिणाम नहीं';
  }

  @override
  String get emptySearchSubtitle =>
      'खोज स्थानीय रूप से आपके डिक्रिप्टेड इंडेक्स पर चलती है।';

  @override
  String get emptyFolderTitle => 'यह फ़ोल्डर खाली है';

  @override
  String get emptyFolderSubtitle =>
      'फ़ाइलें यहाँ खींचें और छोड़ें या अपलोड पर क्लिक करें।';

  @override
  String get folderLabel => 'फ़ोल्डर';

  @override
  String get actionPreview => 'सुरक्षित पूर्वावलोकन';

  @override
  String get actionDownload => 'डाउनलोड करें';

  @override
  String get actionRename => 'नाम बदलें';

  @override
  String get actionMove => 'स्थानांतरित करें';

  @override
  String get actionDelete => 'हटाएँ';

  @override
  String get cancelAction => 'रद्द करें';

  @override
  String get createAction => 'बनाएँ';

  @override
  String get saveAction => 'सहेजें';

  @override
  String get folderNameLabel => 'फ़ोल्डर का नाम';

  @override
  String get folderNameHint => 'उदा. कर दस्तावेज़';

  @override
  String get newNameLabel => 'नया नाम';

  @override
  String moveToTitle(String name) {
    return '\"$name\" को स्थानांतरित करें';
  }

  @override
  String get vaultRootOption => 'मेरा वॉल्ट (रूट)';

  @override
  String get deleteConfirmTitle => 'स्थायी रूप से हटाएँ?';

  @override
  String deleteConfirmBody(String name) {
    return '\"$name\" को एन्क्रिप्टेड वॉल्ट और क्लाउड से हटा दिया जाएगा।';
  }

  @override
  String get saveDecryptedTitle => 'डिक्रिप्ट की गई फ़ाइल सहेजें';

  @override
  String downloadedSnackbar(String name) {
    return 'डाउनलोड और डिक्रिप्ट किया गया: $name';
  }

  @override
  String transferUploading(String name, int percent) {
    return '$name एन्क्रिप्ट और अपलोड हो रहा है ($percent%)';
  }

  @override
  String transferDownloading(String name, int percent) {
    return '$name डाउनलोड और डिक्रिप्ट हो रहा है ($percent%)';
  }

  @override
  String get viewerSubtitle =>
      'मेमोरी में डिक्रिप्ट • बंद करने पर मिटा दिया जाता है';

  @override
  String get viewerDecrypting => 'सुरक्षित रूप से डिक्रिप्ट हो रहा है...';

  @override
  String viewerError(String error) {
    return 'पूर्वावलोकन डिक्रिप्ट करने में असमर्थ:\n$error';
  }

  @override
  String viewerNoPreview(String mimeType, int bytes) {
    return 'इस फ़ाइल प्रकार ($mimeType) के लिए पूर्वावलोकन उपलब्ध नहीं है। फ़ाइल डिक्रिप्ट और सत्यापित है ($bytes बाइट्स)।';
  }

  @override
  String get viewerSaveToDevice => 'डिवाइस पर सहेजें';

  @override
  String viewerPdfVerified(int bytes) {
    return 'सत्यापित PDF दस्तावेज़ • $bytes बाइट्स';
  }

  @override
  String get viewerPdfTempNote =>
      'बंद करने पर अस्थायी कैश फ़ाइल शून्य से ओवरराइट होकर तुरंत हटा दी जाएगी।';

  @override
  String get viewerExportPdf => 'डिक्रिप्टेड PDF निर्यात करें';

  @override
  String get settingsTitle => 'सेटिंग्स';

  @override
  String get biometricToggleTitle => 'बायोमेट्रिक अनलॉक';

  @override
  String get biometricToggleSupported =>
      'Face ID, Touch ID, फ़िंगरप्रिंट या Windows Hello। मास्टर कुंजी केवल हार्डवेयर कीचेन में रहती है।';

  @override
  String get biometricToggleUnsupported =>
      'इस डिवाइस पर बायोमेट्रिक्स उपलब्ध या सेट नहीं है।';

  @override
  String get autoLockTitle => 'निष्क्रियता के बाद ऑटो-लॉक';

  @override
  String get autoLockSubtitle =>
      'मेमोरी से मास्टर कुंजी तुरंत मिटाता है और अस्थायी कैश साफ़ करता है।';

  @override
  String get autoLockNever => 'कभी नहीं';

  @override
  String get appearanceTitle => 'रूप-रंग';

  @override
  String get themeAuto => 'ऑटो';

  @override
  String get themeLight => 'हल्का';

  @override
  String get themeDark => 'गहरा';

  @override
  String get syncSettingsTitle => 'मल्टी-डिवाइस सिंक्रनाइज़ेशन';

  @override
  String get syncSettingsSubtitle =>
      'प्रत्येक लेखन से पहले index.enc का रिमोट ETag / समय जांचता है और ऐप खुलने पर रीफ़्रेश करता है।';

  @override
  String get syncAutoMerge => 'ऑटो-मर्ज';

  @override
  String get syncStrict => 'सख्त';

  @override
  String get vaultIdTitle => 'वॉल्ट ID';

  @override
  String get cryptographyTitle => 'क्रिप्टोग्राफ़ी';

  @override
  String get aboutSecurityTitle => 'परिचय और सुरक्षा';

  @override
  String get aboutSecuritySubtitle =>
      'ज़ीरो-नॉलेज डिज़ाइन, GNU GPLv3 लाइसेंस और GitHub रिपॉजिटरी';

  @override
  String get lockVaultNow => 'वॉल्ट अभी लॉक करें';

  @override
  String get disconnectCloudAccount => 'क्लाउड खाता डिस्कनेक्ट करें';

  @override
  String get aboutTagline => '100% ज़ीरो-नॉलेज क्लाउड वॉल्ट • ओपन सोर्स';

  @override
  String get aboutZkHeading => '100% ज़ीरो-नॉलेज आर्किटेक्चर';

  @override
  String get aboutZkBullet1 =>
      'कोई ZKVdrive सर्वर नहीं: ऐप सीधे आपके डिवाइस और आपके Google Drive के बीच संवाद करता है।';

  @override
  String get aboutZkBullet2 =>
      'पूर्ण क्लाइंट-साइड एन्क्रिप्शन: फ़ाइलें, नाम और फ़ोल्डर अपलोड से पहले स्थानीय रूप से एन्क्रिप्ट होते हैं।';

  @override
  String get aboutZkBullet3 =>
      'स्थानीय Argon2id कुंजी व्युत्पत्ति: आपका मास्टर पासवर्ड कभी डिवाइस से बाहर नहीं जाता।';

  @override
  String get aboutZkBullet4 =>
      'libsodium द्वारा प्रमाणित XChaCha20-Poly1305 और 64 KiB secretstream।';

  @override
  String get aboutZkBullet5 =>
      'केवल हार्डवेयर कीचेन: बायोमेट्रिक्स चालू होने पर मास्टर कुंजी कभी डिस्क पर सादे टेक्स्ट में नहीं लिखी जाती।';

  @override
  String get aboutLicenseHeading => 'GNU GPLv3 मुक्त सॉफ़्टवेयर लाइसेंस';

  @override
  String get aboutLicenseBullet1 =>
      'ZKVdrive GNU General Public License v3.0 (GPLv3) के तहत वितरित मुक्त सॉफ़्टवेयर है।';

  @override
  String get aboutLicenseBullet2 =>
      'सोर्स कोड GPLv3 शर्तों के तहत पूरी तरह ऑडिट, संशोधित और पुनर्वितरित किया जा सकता है।';

  @override
  String get aboutGithubHeading => 'सोर्स कोड और सुरक्षा त्रुटि रिपोर्टिंग';

  @override
  String get aboutOpenGithub => 'GitHub रिपॉजिटरी खोलें';

  @override
  String get aboutGithubCopied =>
      'GitHub लिंक कॉपी किया गया: https://github.com/TMPJ-eng/ZKVdrive';

  @override
  String get googleClientIdMissing =>
      'Google Drive OAuth PKCE सक्षम करने के लिए --dart-define=GOOGLE_CLIENT_ID=... के माध्यम से GOOGLE_CLIENT_ID कॉन्फ़िगर करें।';

  @override
  String currentVersionLabel(String version) {
    return 'संस्करण $version';
  }

  @override
  String get updatesSectionTitle => 'अपडेट';

  @override
  String get updatesManualOnlyNote =>
      'ZKVdrive कभी भी अपने आप अपडेट की जाँच नहीं करता। मांग पर GitHub Releases जांचने के लिए नीचे क्लिक करें।';

  @override
  String get checkForUpdatesButton => 'अपडेट जांचें';

  @override
  String get checkingForUpdates => 'GitHub Releases की जाँच हो रही है...';

  @override
  String updateAvailableMessage(String version) {
    return 'GitHub Releases पर एक नया संस्करण ($version) उपलब्ध है।';
  }

  @override
  String get downloadUpdateButton => 'अपडेट डाउनलोड करें';

  @override
  String appUpToDateMessage(String version) {
    return 'ZKVdrive अप-टू-डेट है (v$version)।';
  }

  @override
  String get updateCheckError =>
      'अभी अपडेट की जाँच नहीं हो सकी। कृपया अपना कनेक्शन जांचें।';

  @override
  String get aboutAndUpdatesChip => 'अपडेट और जानकारी';

  @override
  String get savedAccountsHeading => 'आपके वॉल्ट और खाते';

  @override
  String get addAnotherAccountHeading => 'एक और Drive या वॉल्ट जोड़ें';

  @override
  String get localVaultTitle => 'स्थानीय एन्क्रिप्टेड फ़ोल्डर';

  @override
  String get localVaultSubtitle =>
      'बिना किसी सेटअप के • लोकल डिस्क, SSD, USB या iCloud फ़ोल्डर';

  @override
  String get addGoogleDriveTitle => 'Google Drive खाता कनेक्ट करें';

  @override
  String get accountNameLabel => 'खाते का नाम';

  @override
  String get googleClientIdHelper =>
      'अपना Google Desktop OAuth Client ID और Client Secret एक बार पेस्ट करें (आपके सभी Google Drive खातों के लिए स्थानीय रूप से सहेजा जाएगा)। PKCE के साथ भी Google डेस्कटॉप ऐप्स के लिए दोनों की मांग करता है।';

  @override
  String get connectGoogleButton => 'Google से साइन इन करें';

  @override
  String get switchAccountAction => 'खाता / वॉल्ट बदलें';

  @override
  String get openSetupGuideButton => 'चरण-दर-चरण सेटअप गाइड (2 मिनट)';

  @override
  String get googleGuideTitle => 'Google Drive सेटअप गाइड';

  @override
  String get googleGuideIntro =>
      'चूंकि ZKVdrive में कोई सर्वर नहीं है, आप अपने निःशुल्क Google OAuth Client ID से सीधे Google Drive से जुड़ते हैं। यह केवल एक बार करना है — इसके बाद आप 1, 2 या कितने भी Google Drive खाते जोड़ सकते हैं।';

  @override
  String get googleGuideStep1Title => 'निःशुल्क Google Cloud प्रोजेक्ट बनाएँ';

  @override
  String get googleGuideStep1Body =>
      'Google Cloud Console खोलें और \"ZKVdrive\" नाम से नया प्रोजेक्ट बनाएँ (कोई कार्ड आवश्यक नहीं)।';

  @override
  String get googleGuideOpenCloudConsole => 'Google Cloud पर प्रोजेक्ट बनाएँ';

  @override
  String get googleGuideStep2Title => 'Google Drive API सक्षम करें';

  @override
  String get googleGuideStep2Body =>
      'अपने ZKVdrive प्रोजेक्ट में Google Drive API पेज खोलें और \"Enable\" पर क्लिक करें।';

  @override
  String get googleGuideOpenDriveApi => 'Google Drive API खोलें';

  @override
  String get googleGuideStep3Title => 'OAuth सहमति स्क्रीन कॉन्फ़िगर करें';

  @override
  String get googleGuideStep3Body =>
      '\"External\" चुनें, \"ZKVdrive\" और अपना ईमेल दर्ज करें। Scopes में केवल नीचे दिया गया न्यूनतम drive.file स्कोप जोड़ें और Test users में वे सभी Gmail पते जोड़ें जिन्हें आप कनेक्ट करना चाहते हैं।';

  @override
  String get googleGuideOpenConsentScreen => 'OAuth सहमति स्क्रीन खोलें';

  @override
  String get copyScopeTooltip => 'स्कोप कॉपी करें';

  @override
  String get googleGuideStep4Title => 'डेस्कटॉप OAuth Client ID बनाएँ';

  @override
  String get googleGuideStep4Body =>
      'Credentials → «Create Credentials» → «OAuth client ID» → Application type: «Desktop app» पर जाएं। Client ID (.apps.googleusercontent.com) और Client Secret (GOCSPX-...) दोनों कॉपी करें: डेस्कटॉप ऐप्स पर Google दोनों की मांग करता है।';

  @override
  String get googleGuideOpenCredentials => 'Credentials पेज खोलें';

  @override
  String get googleGuideStep5Title =>
      'अपना Client ID और Secret एक बार पेस्ट करें';

  @override
  String get googleGuideStep5Body =>
      'नीचे दोनों मान पेस्ट करें और सहेजें और आगे बढ़ें पर टैप करें। ये आपके सभी Google Drive खातों के लिए स्थानीय रूप से सहेजे जाएंगे।';

  @override
  String get googleGuideSaveAndContinue => 'सहेजें और जारी रखें';

  @override
  String get downloadAndInstallButton => 'डाउनलोड और इंस्टॉल करें';

  @override
  String get openOnGithubButton => 'GitHub पर खोलें';

  @override
  String downloadingUpdateProgress(int percent) {
    return 'डाउनलोड हो रहा है $percent%...';
  }

  @override
  String get verifyingUpdateChecksum => 'SHA-256 चेकसम सत्यापित हो रहा है...';

  @override
  String get updateReadyInstalled =>
      'अपडेट सत्यापित (SHA-256 OK) होकर खुल गया है। ZKVdrive को बदलने के लिए इंस्टॉलर का पालन करें — आपके वॉल्ट और सेटिंग्स सुरक्षित रहेंगे।';

  @override
  String get updateOpenInstallerAgain => 'इंस्टॉलर फिर से खोलें';

  @override
  String updateDownloadFailed(String error) {
    return 'अपडेट डाउनलोड या SHA-256 सत्यापन विफल: $error';
  }

  @override
  String get googleClientSecretLabel => 'Google OAuth Client Secret (डेस्कटॉप)';

  @override
  String get googleGuideTestUsersWarning =>
      'महत्वपूर्ण: Audience → Test users के अंतर्गत आपको हर वह Gmail पता जोड़ना होगा जिसे आप कनेक्ट करना चाहते हैं, वरना Google साइन-इन ब्लॉक कर देगा (त्रुटि 403)।';

  @override
  String get uploadFolderAction => 'फ़ोल्डर अपलोड करें';

  @override
  String get restartToUpdateButton => 'अपडेट के लिए रीस्टार्ट करें';

  @override
  String updateReadyToRestart(String version) {
    return 'अपडेट $version सत्यापित (SHA-256 OK) होकर तैयार है। इसे अपने-आप लागू करने के लिए रीस्टार्ट पर क्लिक करें — आपके वॉल्ट और सेटिंग्स सुरक्षित रहेंगे।';
  }

  @override
  String get preparingUpdateInstall => 'अपडेट तैयार किया जा रहा है...';

  @override
  String get foldersSectionLabel => 'फ़ोल्डर';

  @override
  String get filesSectionLabel => 'फ़ाइलें';

  @override
  String get gridViewTooltip => 'ग्रिड व्यू';

  @override
  String get listViewTooltip => 'लिस्ट व्यू';

  @override
  String storageUsedLabel(int count, String size) {
    return '$count एन्क्रिप्टेड फ़ाइलें • $size';
  }

  @override
  String get multiSyncAction => 'अन्य वॉल्ट में सिंक करें';

  @override
  String get multiSyncDialogTitle => 'अन्य वॉल्ट में कॉपी करें';

  @override
  String get multiSyncDialogSubtitle =>
      'इस सामग्री को कॉपी और पुनः एन्क्रिप्ट करने के लिए एक या अधिक वॉल्ट (Google Drive, लोकल फ़ोल्डर आदि) चुनें। पहले से मौजूद समान फ़ाइलें छोड़ दी जाएंगी।';

  @override
  String get multiSyncNoOtherVaults =>
      'कई ड्राइव पर फ़ोल्डर मिरर करने के लिए पहले एक और Google Drive या लोकल वॉल्ट जोड़ें।';

  @override
  String get multiSyncLockedHint =>
      'चुनने के लिए इस सत्र में इस वॉल्ट को एक बार अनलॉक करें';

  @override
  String multiSyncStartButton(int count) {
    return 'अभी सिंक करें ($count)';
  }

  @override
  String multiSyncDoneSnackbar(int copied, int vaults, int skipped) {
    return '$copied फ़ाइलें $vaults वॉल्ट में कॉपी की गईं ($skipped पहले से अप-टू-डेट)।';
  }

  @override
  String get autoMirrorSectionTitle => 'ऑटोमैटिक मल्टी-वॉल्ट बैकअप';

  @override
  String get autoMirrorSectionSubtitle =>
      'इस वॉल्ट में जोड़ी गई हर नई फ़ाइल या फ़ोल्डर अपने-आप सक्रिय बैकअप वॉल्ट में उनकी अलग मास्टर कुंजी से पुनः एन्क्रिप्ट होकर कॉपी हो जाती है (डिलीट कभी कॉपी नहीं होता)।';

  @override
  String get autoMirrorToggleInDialog =>
      'भविष्य की सभी फ़ाइलों को भी इन वॉल्ट में ऑटोमैटिक सिंक करें';

  @override
  String autoMirrorActiveBadge(int count) {
    return 'ऑटो-बैकअप सक्रिय ($count)';
  }

  @override
  String get securityModeTitle => 'सुरक्षा मोड';

  @override
  String get securityModeChillLabel => 'चिल (दैनिक)';

  @override
  String get securityModeUltraLabel => 'अल्ट्रा-सिक्योर';

  @override
  String get securityModeChillDesc =>
      'Google Drive पर 100% एन्क्रिप्टेड रहता है, लेकिन इस डिवाइस पर हर बार पासवर्ड डाले बिना सीधे आपकी फ़ाइलें खोलता है (ऑटो-लॉक बंद)।';

  @override
  String get securityModeUltraDesc =>
      'अधिकतम सुरक्षा: इस डिवाइस पर कभी कुंजी सेव नहीं करता, हर बार मास्टर पासवर्ड मांगता है और निष्क्रियता के बाद ऑटो-लॉक हो जाता है।';

  @override
  String get rememberOnThisDeviceLabel => 'इस डिवाइस पर अनलॉक रहें (चिल मोड)';

  @override
  String get addWebDavTitle => 'WebDAV / Nextcloud कनेक्ट करें';

  @override
  String get webDavUrlLabel => 'सर्वर URL (HTTPS)';

  @override
  String get webDavUsernameLabel => 'उपयोगकर्ता नाम';

  @override
  String get webDavPasswordLabel => 'पासवर्ड या ऐप पासवर्ड';

  @override
  String get webDavHelper =>
      'Nextcloud, ownCloud, Synology NAS, kDrive, Koofr या किसी भी WebDAV सर्वर के साथ काम करता है। पासवर्ड आपके OS कीचेन में सुरक्षित रहता है।';
}
