// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'ZKVdrive';

  @override
  String get checkingVault => 'جاري التحقق من ZKVdrive_Vault/...';

  @override
  String get authSubtitle =>
      'خزنة مشفّرة بالكامل بمعرفة صفرية على سحابتك الخاصة. بدون خوادم وسيطة، ومفاتيح تُشتق محليًا.';

  @override
  String get chooseCloudStorage => 'اختر مزوّد التخزين السحابي';

  @override
  String get googleDriveSubtitle =>
      'OAuth 2.0 PKCE • وصول محصور في ZKVdrive_Vault/';

  @override
  String get activeBadge => 'نشط';

  @override
  String get comingSoonBadge => 'قريبًا';

  @override
  String get oneDriveSubtitle => 'تخزين شخصي وللأعمال';

  @override
  String get dropboxSubtitle => 'مزامنة مشفّرة من طرف إلى طرف';

  @override
  String get webDavSubtitle => 'خادم WebDAV مستضاف ذاتيًا';

  @override
  String get languageLabel => 'اللغة';

  @override
  String get systemDefaultLanguage => 'لغة النظام';

  @override
  String get createVaultTitle => 'إنشاء خزنتك';

  @override
  String get changeCloud => 'تغيير السحابة';

  @override
  String get noVaultDetectedTitle => 'لم يتم العثور على خزنة في هذا Drive';

  @override
  String get noVaultDetectedSubtitle =>
      'اختر كلمة مرور رئيسية قوية. يتم اشتقاق مفتاح Argon2id محليًا ولا تغادر جهازك أبدًا.';

  @override
  String get masterPasswordLabel => 'كلمة المرور الرئيسية';

  @override
  String get confirmMasterPasswordLabel => 'تأكيد كلمة المرور الرئيسية';

  @override
  String get passwordsDoNotMatch => 'كلمتا المرور غير متطابقتين';

  @override
  String get argon2Moderate => 'متوسط';

  @override
  String get argon2Fast => 'سريع';

  @override
  String get generatingArgon2Keys => 'جاري توليد مفاتيح Argon2id...';

  @override
  String get createEncryptedVault => 'إنشاء الخزنة المشفّرة';

  @override
  String strengthPrefix(String label) {
    return 'القوة: $label';
  }

  @override
  String get strengthWeak => 'ضعيفة';

  @override
  String get strengthFair => 'متوسطة';

  @override
  String get strengthGood => 'جيدة';

  @override
  String get strengthExcellent => 'ممتازة';

  @override
  String get passwordMinHint => '8 أحرف على الأقل (يُنصح بـ 12+)';

  @override
  String get criteriaMinLength => '12+ حرفًا';

  @override
  String get criteriaUpperLower => 'أحرف كبيرة/صغيرة';

  @override
  String get criteriaDigits => 'أرقام';

  @override
  String get criteriaSymbols => 'رموز';

  @override
  String get recoveryKeyMandatoryTitle => 'مفتاح الاسترداد الإلزامي';

  @override
  String get recoveryKeyWarning =>
      'لا يمكن لـ ZKVdrive إعادة تعيين كلمة مرورك. احفظ مفتاح الاسترداد هذا دون اتصال (ورقيًا أو في مدير كلمات المرور): سيُعرض مرة واحدة فقط.';

  @override
  String get yourRecoveryKeyLabel => 'مفتاح الاسترداد الخاص بك (256 بت)';

  @override
  String get copyRecoveryKey => 'نسخ مفتاح الاسترداد';

  @override
  String get recoveryKeyCopied => 'تم نسخ مفتاح الاسترداد إلى الحافظة';

  @override
  String get recoverySavedCheckbox =>
      'لقد حفظت مفتاح الاسترداد في مكان آمن وأدرك أنه ضروري عند نسيان كلمة المرور.';

  @override
  String get enterMyVault => 'الدخول إلى خزنتي';

  @override
  String get unlockTitle => 'فتح قفل ZKVdrive';

  @override
  String get disconnect => 'قطع الاتصال';

  @override
  String get vaultLockedTitle => 'الخزنة المشفّرة مقفلة';

  @override
  String get vaultRecoveryTitle => 'استرداد الخزنة';

  @override
  String get unlockPasswordSubtitle =>
      'أدخل كلمة المرور الرئيسية لفك تشفير خزنتك محليًا.';

  @override
  String get unlockRecoverySubtitle =>
      'أدخل مفتاح الاسترداد (مجموعات من 4 أحرف) لفك تشفير المفتاح الرئيسي محليًا.';

  @override
  String get recoveryKeyInputLabel => 'مفتاح الاسترداد (XXXX-XXXX-...)';

  @override
  String get decryptingLocally => 'جاري فك التشفير محليًا...';

  @override
  String get unlockButton => 'فتح القفل';

  @override
  String get unlockWithBiometrics => 'فتح القفل بالبصمة / الوجه';

  @override
  String get useMasterPassword => 'استخدام كلمة المرور الرئيسية';

  @override
  String get forgotPasswordUseRecovery =>
      'نسيت كلمة المرور؟ استخدم مفتاح الاسترداد';

  @override
  String get invalidPasswordError => 'كلمة المرور الرئيسية غير صحيحة.';

  @override
  String get invalidRecoveryKeyError => 'مفتاح الاسترداد غير صالح أو خاطئ.';

  @override
  String get biometricCancelledError =>
      'تم إلغاء التحقق الحيوي أو المفتاح غير متوفر.';

  @override
  String get navMyVault => 'خزنتي';

  @override
  String get navRecents => 'الأخيرة';

  @override
  String get navSettings => 'الإعدادات';

  @override
  String get uploadAction => 'رفع';

  @override
  String get newFolderAction => 'مجلد جديد';

  @override
  String get newAction => 'جديد';

  @override
  String get lockAction => 'قفل';

  @override
  String get syncAction => 'مزامنة';

  @override
  String get syncedSnackbar => 'تمت مزامنة الخزنة مع السحابة.';

  @override
  String get searchPlaceholder => 'ابحث في الخزنة (بحث محلي 100%)...';

  @override
  String get dropOverlayText => 'أسقط الملفات هنا لتشفيرها ورفعها';

  @override
  String emptySearchTitle(String query) {
    return 'لا توجد نتائج لـ «$query»';
  }

  @override
  String get emptySearchSubtitle =>
      'يجري البحث محليًا داخل الفهرس المفكوك تشفيره.';

  @override
  String get emptyFolderTitle => 'هذا المجلد فارغ';

  @override
  String get emptyFolderSubtitle => 'اسحب الملفات وأفلتها هنا أو انقر على رفع.';

  @override
  String get folderLabel => 'مجلد';

  @override
  String get actionPreview => 'معاينة آمنة';

  @override
  String get actionDownload => 'تنزيل';

  @override
  String get actionRename => 'إعادة التسمية';

  @override
  String get actionMove => 'نقل';

  @override
  String get actionDelete => 'حذف';

  @override
  String get cancelAction => 'إلغاء';

  @override
  String get createAction => 'إنشاء';

  @override
  String get saveAction => 'حفظ';

  @override
  String get folderNameLabel => 'اسم المجلد';

  @override
  String get folderNameHint => 'مثال: مستندات مالية';

  @override
  String get newNameLabel => 'الاسم الجديد';

  @override
  String moveToTitle(String name) {
    return 'نقل «$name» إلى';
  }

  @override
  String get vaultRootOption => 'خزنتي (الجذر)';

  @override
  String get deleteConfirmTitle => 'حذف نهائي؟';

  @override
  String deleteConfirmBody(String name) {
    return 'سيتم حذف «$name» من الخزنة المشفّرة ومن السحابة.';
  }

  @override
  String get saveDecryptedTitle => 'حفظ الملف المفكوك تشفيره';

  @override
  String downloadedSnackbar(String name) {
    return 'تم التنزيل وفك التشفير: $name';
  }

  @override
  String transferUploading(String name, int percent) {
    return 'تشفير ورفع $name ($percent%)';
  }

  @override
  String transferDownloading(String name, int percent) {
    return 'تنزيل وفك تشفير $name ($percent%)';
  }

  @override
  String get viewerSubtitle => 'مفكوك التشفير في الذاكرة • يُمسح عند الإغلاق';

  @override
  String get viewerDecrypting => 'جاري فك التشفير بأمان...';

  @override
  String viewerError(String error) {
    return 'تعذّر فك تشفير المعاينة:\n$error';
  }

  @override
  String viewerNoPreview(String mimeType, int bytes) {
    return 'المعاينة المدمجة غير متاحة لهذا النوع ($mimeType). تم فك التشفير والتحقق ($bytes بايت).';
  }

  @override
  String get viewerSaveToDevice => 'حفظ على الجهاز';

  @override
  String viewerPdfVerified(int bytes) {
    return 'مستند PDF تم التحقق منه • $bytes بايت';
  }

  @override
  String get viewerPdfTempNote =>
      'سيتم الكتابة فوق الملف المؤقت بالأصفار وحذفه فور الإغلاق.';

  @override
  String get viewerExportPdf => 'تصدير ملف PDF';

  @override
  String get settingsTitle => 'الإعدادات';

  @override
  String get biometricToggleTitle => 'فتح القفل الحيوي';

  @override
  String get biometricToggleSupported =>
      'Face ID أو Touch ID أو البصمة أو Windows Hello. يُحفظ المفتاح الرئيسي داخل المخزن الآمن للجهاز فقط.';

  @override
  String get biometricToggleUnsupported =>
      'المصادقة الحيوية غير متوفرة على هذا الجهاز.';

  @override
  String get autoLockTitle => 'قفل تلقائي بعد الخمول';

  @override
  String get autoLockSubtitle =>
      'يمسح المفتاح الرئيسي فورًا من الذاكرة ويحذف الملفات المؤقتة.';

  @override
  String get autoLockNever => 'أبدًا';

  @override
  String get appearanceTitle => 'المظهر';

  @override
  String get themeAuto => 'تلقائي';

  @override
  String get themeLight => 'فاتح';

  @override
  String get themeDark => 'داكن';

  @override
  String get syncSettingsTitle => 'مزامنة متعددة الأجهزة';

  @override
  String get syncSettingsSubtitle =>
      'يتحقق من ETag وتاريخ تعديل index.enc قبل كل كتابة ويحدّث تلقائيًا عند العودة للتطبيق.';

  @override
  String get syncAutoMerge => 'دمج تلقائي';

  @override
  String get syncStrict => 'صارم';

  @override
  String get vaultIdTitle => 'معرّف الخزنة';

  @override
  String get cryptographyTitle => 'التشفير';

  @override
  String get aboutSecurityTitle => 'حول التطبيق والأمان';

  @override
  String get aboutSecuritySubtitle =>
      'تصميم المعرفة الصفرية، رخصة GNU GPLv3 ومستودع GitHub';

  @override
  String get lockVaultNow => 'قفل الخزنة الآن';

  @override
  String get disconnectCloudAccount => 'فصل الحساب السحابي';

  @override
  String get aboutTagline => 'خزنة سحابية بمعرفة صفرية 100% • مفتوحة المصدر';

  @override
  String get aboutZkHeading => 'بنية معرفة صفرية 100%';

  @override
  String get aboutZkBullet1 =>
      'بدون خوادم ZKVdrive: يتصل التطبيق مباشرة بين جهازك وحسابك السحابي (Google Drive).';

  @override
  String get aboutZkBullet2 =>
      'تشفير كامل على جهاز العميل: تُشفّر ملفاتك وأسماؤها والمجلدات محليًا قبل الرفع.';

  @override
  String get aboutZkBullet3 =>
      'اشتقاق محلي عبر Argon2id: كلمة مرورك الرئيسية لا تغادر جهازك أبدًا.';

  @override
  String get aboutZkBullet4 =>
      'تشفير مصادق XChaCha20-Poly1305 وتدفق 64 كيلوبايت عبر libsodium: سرية وسلامة واستهلاك منخفض للذاكرة.';

  @override
  String get aboutZkBullet5 =>
      'المخزن العتادي فقط: عند تفعيل البصمة يبقى المفتاح الرئيسي داخل المخزن الآمن ولا يُكتب كنص عادي على القرص.';

  @override
  String get aboutLicenseHeading => 'رخصة البرمجيات الحرة GNU GPLv3';

  @override
  String get aboutLicenseBullet1 =>
      'ZKVdrive برنامج حر موزّع بموجب رخصة GNU General Public License v3.0 (GPLv3).';

  @override
  String get aboutLicenseBullet2 =>
      'الشيفرة المصدرية قابلة للتدقيق والتعديل وإعادة التوزيع بالكامل وفق شروط GPLv3.';

  @override
  String get aboutGithubHeading => 'الشيفرة المصدرية والإبلاغ عن الثغرات';

  @override
  String get aboutOpenGithub => 'فتح مستودع GitHub';

  @override
  String get aboutGithubCopied =>
      'تم نسخ رابط GitHub: https://github.com/TMPJ-eng/ZKVdrive';

  @override
  String get googleClientIdMissing =>
      'قم بتعيين GOOGLE_CLIENT_ID عبر --dart-define=GOOGLE_CLIENT_ID=... لتفعيل Google Drive OAuth PKCE.';

  @override
  String currentVersionLabel(String version) {
    return 'الإصدار $version';
  }

  @override
  String get updatesSectionTitle => 'التحديثات';

  @override
  String get updatesManualOnlyNote =>
      'لا يتحقق ZKVdrive من التحديثات تلقائيًا أبدًا. انقر أدناه للتحقق يدويًا من GitHub Releases.';

  @override
  String get checkForUpdatesButton => 'التحقق من التحديثات';

  @override
  String get checkingForUpdates => 'جاري التحقق من GitHub Releases...';

  @override
  String updateAvailableMessage(String version) {
    return 'يتوفر إصدار أحدث ($version) على GitHub Releases.';
  }

  @override
  String get downloadUpdateButton => 'تنزيل التحديث';

  @override
  String appUpToDateMessage(String version) {
    return 'تطبيق ZKVdrive محدّث (v$version).';
  }

  @override
  String get updateCheckError =>
      'تعذّر التحقق من التحديثات حاليًا. يرجى التحقق من اتصالك.';

  @override
  String get aboutAndUpdatesChip => 'التحديثات والمعلومات';

  @override
  String get savedAccountsHeading => 'خزناتك وحساباتك';

  @override
  String get addAnotherAccountHeading => 'إضافة Drive أو خزنة أخرى';

  @override
  String get localVaultTitle => 'مجلد محلي مشفّر';

  @override
  String get localVaultSubtitle =>
      'بدون إعداد • قرص محلي أو SSD خارجي أو USB أو مجلد iCloud';

  @override
  String get addGoogleDriveTitle => 'ربط حساب Google Drive';

  @override
  String get accountNameLabel => 'اسم الحساب';

  @override
  String get googleClientIdHelper =>
      'ألصق معرّف العميل (Client ID) وسرّ العميل (Client Secret) لتطبيق سطح المكتب من Google مرة واحدة (يُحفظان محليًا لجميع حسابات Google Drive لديك). تتطلب Google كليهما لتطبيقات سطح المكتب حتى مع PKCE.';

  @override
  String get connectGoogleButton => 'تسجيل الدخول عبر Google';

  @override
  String get switchAccountAction => 'تبديل الحساب / الخزنة';

  @override
  String get openSetupGuideButton => 'دليل الإعداد خطوة بخطوة (دقيقتان)';

  @override
  String get googleGuideTitle => 'دليل إعداد Google Drive';

  @override
  String get googleGuideIntro =>
      'لأن ZKVdrive يعمل بدون خوادم وسيطة، يتم الاتصال بـ Google Drive باستخدام معرّف Google OAuth المجاني الخاص بك. تقوم بهذه الخطوة مرة واحدة فقط، ثم يمكنك ربط حساب أو عدة حسابات بنقرة واحدة.';

  @override
  String get googleGuideStep1Title => 'إنشاء مشروع مجاني على Google Cloud';

  @override
  String get googleGuideStep1Body =>
      'افتح Google Cloud Console وأنشئ مشروعًا جديدًا باسم \"ZKVdrive\" (لا يتطلب بطاقة بنكية).';

  @override
  String get googleGuideOpenCloudConsole => 'إنشاء مشروع على Google Cloud';

  @override
  String get googleGuideStep2Title => 'تفعيل واجهة Google Drive API';

  @override
  String get googleGuideStep2Body =>
      'داخل مشروع ZKVdrive، افتح صفحة Google Drive API ثم انقر على «Enable».';

  @override
  String get googleGuideOpenDriveApi => 'فتح Google Drive API';

  @override
  String get googleGuideStep3Title => 'إعداد شاشة موافقة OAuth';

  @override
  String get googleGuideStep3Body =>
      'اختر «External»، وأدخل \"ZKVdrive\" وبريدك الإلكتروني. في النطاقات (Scopes) أضف النطاق الأدنى drive.file أدناه فقط، وفي Test users أضف كل بريد Gmail تريد ربطه.';

  @override
  String get googleGuideOpenConsentScreen => 'فتح شاشة موافقة OAuth';

  @override
  String get copyScopeTooltip => 'نسخ النطاق';

  @override
  String get googleGuideStep4Title => 'إنشاء معرّف عميل OAuth لسطح المكتب';

  @override
  String get googleGuideStep4Body =>
      'انتقل إلى بيانات الاعتماد ← إنشاء بيانات اعتماد ← معرّف عميل OAuth ← نوع التطبيق: «تطبيق سطح مكتب» (Desktop app). انسخ كلاً من Client ID (.apps.googleusercontent.com) وClient Secret (GOCSPX-...) لأن Google تتطلب كليهما على سطح المكتب.';

  @override
  String get googleGuideOpenCredentials => 'فتح صفحة Credentials';

  @override
  String get googleGuideStep5Title => 'ألصق Client ID وClient Secret مرة واحدة';

  @override
  String get googleGuideStep5Body =>
      'ألصق القيمتين أدناه واضغط حفظ ومتابعة. سيتم حفظهما محليًا لجميع حسابات Google Drive لديك.';

  @override
  String get googleGuideSaveAndContinue => 'حفظ ومتابعة';

  @override
  String get downloadAndInstallButton => 'تنزيل وتثبيت';

  @override
  String get openOnGithubButton => 'فتح على GitHub';

  @override
  String downloadingUpdateProgress(int percent) {
    return 'جارٍ التنزيل $percent%...';
  }

  @override
  String get verifyingUpdateChecksum => 'جارٍ التحقق من بصمة SHA-256...';

  @override
  String get updateReadyInstalled =>
      'تم التحقق من التحديث (SHA-256 سليم) وفتحه. اتبع المثبّت لاستبدال ZKVdrive — ستبقى خزائنك وإعداداتك محفوظة.';

  @override
  String get updateOpenInstallerAgain => 'فتح المثبّت مرة أخرى';

  @override
  String updateDownloadFailed(String error) {
    return 'فشل تنزيل التحديث أو التحقق من SHA-256: $error';
  }

  @override
  String get googleClientSecretLabel => 'سرّ عميل Google OAuth (سطح المكتب)';

  @override
  String get googleGuideTestUsersWarning =>
      'مهم: في قسم الجمهور (Audience) ← المستخدمون التجريبيون (Test users)، يجب إضافة كل عنوان Gmail تريد ربطه، وإلا ستحظر Google تسجيل الدخول (خطأ 403).';

  @override
  String get uploadFolderAction => 'رفع مجلد';

  @override
  String get restartToUpdateButton => 'إعادة التشغيل للتحديث';

  @override
  String updateReadyToRestart(String version) {
    return 'التحديث $version تم التحقق منه (SHA-256 سليم) وجاهز. اضغط إعادة التشغيل لتطبيقه تلقائيًا — ستبقى خزائنك وإعداداتك محفوظة.';
  }

  @override
  String get preparingUpdateInstall => 'جارٍ تجهيز التحديث...';

  @override
  String get foldersSectionLabel => 'المجلدات';

  @override
  String get filesSectionLabel => 'الملفات';

  @override
  String get gridViewTooltip => 'عرض شبكي';

  @override
  String get listViewTooltip => 'عرض قائمة';

  @override
  String storageUsedLabel(int count, String size) {
    return '$count ملفات مشفّرة • $size';
  }

  @override
  String get multiSyncAction => 'مزامنة إلى خزائن أخرى';

  @override
  String get multiSyncDialogTitle => 'نسخ إلى خزائن أخرى';

  @override
  String get multiSyncDialogSubtitle =>
      'اختر خزنة أو أكثر (Google Drive أو مجلد محلي) لنسخ هذا المحتوى وإعادة تشفيره فيها. يتم تخطي الملفات المتطابقة تلقائيًا.';

  @override
  String get multiSyncNoOtherVaults =>
      'أضف حساب Google Drive أو خزنة محلية أخرى أولاً للمزامنة عبر عدة خزائن.';

  @override
  String get multiSyncLockedHint =>
      'افتح هذه الخزنة مرة واحدة في هذه الجلسة لتحديدها';

  @override
  String multiSyncStartButton(int count) {
    return 'مزامنة الآن ($count)';
  }

  @override
  String multiSyncDoneSnackbar(int copied, int vaults, int skipped) {
    return 'تم نسخ $copied ملف(ات) إلى $vaults خزنة ($skipped محدثة بالفعل).';
  }

  @override
  String get autoMirrorSectionTitle => 'النسخ الاحتياطي التلقائي متعدد الخزائن';

  @override
  String get autoMirrorSectionSubtitle =>
      'يتم نسخ كل ملف أو مجلد جديد يُضاف إلى هذه الخزنة تلقائيًا وإعادة تشفيره في الخزائن المفعّلة بمفتاحها الرئيسي الخاص (لا يتم حذف أي ملفات في النسخ الاحتياطية).';

  @override
  String get autoMirrorToggleInDialog =>
      'مزامنة جميع الملفات المستقبلية تلقائيًا إلى هذه الخزائن أيضًا';

  @override
  String autoMirrorActiveBadge(int count) {
    return 'النسخ التلقائي نشط ($count)';
  }

  @override
  String get securityModeTitle => 'وضع الأمان';

  @override
  String get securityModeChillLabel => 'مريح (يومي)';

  @override
  String get securityModeUltraLabel => 'أمان فائق';

  @override
  String get securityModeChillDesc =>
      'مشفّر 100% على Google Drive، لكنه يفتح مباشرة على هذا الجهاز دون إعادة كتابة كلمة المرور في كل مرة (القفل التلقائي متوقف).';

  @override
  String get securityModeUltraDesc =>
      'أقصى أمان: لا يحفظ مفتاحك أبدًا على هذا الجهاز، يطلب كلمة المرور الرئيسية عند كل فتح، ويقفل تلقائيًا بعد الخمول.';

  @override
  String get rememberOnThisDeviceLabel =>
      'البقاء مفتوحًا على هذا الجهاز (الوضع المريح)';

  @override
  String get addWebDavTitle => 'ربط WebDAV / Nextcloud';

  @override
  String get webDavUrlLabel => 'رابط الخادم (HTTPS)';

  @override
  String get webDavUsernameLabel => 'اسم المستخدم';

  @override
  String get webDavPasswordLabel => 'كلمة المرور أو كلمة مرور التطبيق';

  @override
  String get webDavHelper =>
      'يعمل مع Nextcloud وownCloud وSynology NAS وkDrive وKoofr وأي خادم WebDAV. تُحفظ كلمة المرور بأمان في سلسلة مفاتيح النظام.';
}
