// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => 'ZKVdrive';

  @override
  String get checkingVault => '正在检查 ZKVdrive_Vault/...';

  @override
  String get authSubtitle => '部署在您自有云盘上的 100% 零知识加密保险库。无中转服务器，密钥完全在本地派生。';

  @override
  String get chooseCloudStorage => '选择您的云存储';

  @override
  String get googleDriveSubtitle => 'OAuth 2.0 PKCE • 仅限访问 ZKVdrive_Vault/';

  @override
  String get activeBadge => '可用';

  @override
  String get comingSoonBadge => '即将推出';

  @override
  String get oneDriveSubtitle => '个人与企业云存储';

  @override
  String get dropboxSubtitle => '端到端加密同步';

  @override
  String get webDavSubtitle => '自托管 WebDAV 服务器';

  @override
  String get languageLabel => '语言';

  @override
  String get systemDefaultLanguage => '跟随系统';

  @override
  String get createVaultTitle => '创建您的保险库';

  @override
  String get changeCloud => '切换云盘';

  @override
  String get noVaultDetectedTitle => '此云盘上未检测到保险库';

  @override
  String get noVaultDetectedSubtitle =>
      '请设置高强度主密码。主密码在本地通过 Argon2id 派生密钥，永不离开您的设备。';

  @override
  String get masterPasswordLabel => '主密码';

  @override
  String get confirmMasterPasswordLabel => '确认主密码';

  @override
  String get passwordsDoNotMatch => '两次输入的密码不一致';

  @override
  String get argon2Moderate => '标准';

  @override
  String get argon2Fast => '快速';

  @override
  String get generatingArgon2Keys => '正在生成 Argon2id 密钥...';

  @override
  String get createEncryptedVault => '创建加密保险库';

  @override
  String strengthPrefix(String label) {
    return '密码强度：$label';
  }

  @override
  String get strengthWeak => '弱';

  @override
  String get strengthFair => '中';

  @override
  String get strengthGood => '良';

  @override
  String get strengthExcellent => '极强';

  @override
  String get passwordMinHint => '至少 8 位（建议 12 位以上）';

  @override
  String get criteriaMinLength => '12+ 位';

  @override
  String get criteriaUpperLower => '大小写字母';

  @override
  String get criteriaDigits => '数字';

  @override
  String get criteriaSymbols => '符号';

  @override
  String get recoveryKeyMandatoryTitle => '必须保存恢复密钥';

  @override
  String get recoveryKeyWarning =>
      'ZKVdrive 无法重置您的主密码。请将此恢复密钥离线保存（纸质或密码管理器），它仅显示这一次。';

  @override
  String get yourRecoveryKeyLabel => '您的恢复密钥（256 位）';

  @override
  String get copyRecoveryKey => '复制恢复密钥';

  @override
  String get recoveryKeyCopied => '恢复密钥已复制到剪贴板';

  @override
  String get recoverySavedCheckbox => '我已妥善保存恢复密钥，并明白忘记密码时必须使用它。';

  @override
  String get enterMyVault => '进入我的保险库';

  @override
  String get unlockTitle => '解锁 ZKVdrive';

  @override
  String get disconnect => '断开连接';

  @override
  String get vaultLockedTitle => '加密保险库已锁定';

  @override
  String get vaultRecoveryTitle => '恢复保险库';

  @override
  String get unlockPasswordSubtitle => '输入主密码以在本地解密您的保险库。';

  @override
  String get unlockRecoverySubtitle => '输入恢复密钥（4 字符分组）以在本地解密主密钥。';

  @override
  String get recoveryKeyInputLabel => '恢复密钥 (XXXX-XXXX-...)';

  @override
  String get decryptingLocally => '正在本地解密...';

  @override
  String get unlockButton => '解锁';

  @override
  String get unlockWithBiometrics => '使用生物识别解锁';

  @override
  String get useMasterPassword => '使用主密码';

  @override
  String get forgotPasswordUseRecovery => '忘记密码？使用恢复密钥';

  @override
  String get invalidPasswordError => '主密码不正确。';

  @override
  String get invalidRecoveryKeyError => '恢复密钥无效或不正确。';

  @override
  String get biometricCancelledError => '生物识别已取消或密钥不可用。';

  @override
  String get navMyVault => '我的保险库';

  @override
  String get navRecents => '最近';

  @override
  String get navSettings => '设置';

  @override
  String get uploadAction => '上传';

  @override
  String get newFolderAction => '新建文件夹';

  @override
  String get newAction => '新建';

  @override
  String get lockAction => '锁定';

  @override
  String get syncAction => '同步';

  @override
  String get syncedSnackbar => '保险库已与云端同步。';

  @override
  String get searchPlaceholder => '搜索保险库（100% 本地搜索）...';

  @override
  String get dropOverlayText => '将文件拖放到此处以加密并上传';

  @override
  String emptySearchTitle(String query) {
    return '未找到“$query”的结果';
  }

  @override
  String get emptySearchSubtitle => '搜索完全在本地解密的索引中运行。';

  @override
  String get emptyFolderTitle => '此文件夹为空';

  @override
  String get emptyFolderSubtitle => '拖放文件到此处或点击上传。';

  @override
  String get folderLabel => '文件夹';

  @override
  String get actionPreview => '安全预览';

  @override
  String get actionDownload => '下载';

  @override
  String get actionRename => '重命名';

  @override
  String get actionMove => '移动';

  @override
  String get actionDelete => '删除';

  @override
  String get cancelAction => '取消';

  @override
  String get createAction => '创建';

  @override
  String get saveAction => '保存';

  @override
  String get folderNameLabel => '文件夹名称';

  @override
  String get folderNameHint => '例如：税务文档';

  @override
  String get newNameLabel => '新名称';

  @override
  String moveToTitle(String name) {
    return '将“$name”移动到';
  }

  @override
  String get vaultRootOption => '我的保险库（根目录）';

  @override
  String get deleteConfirmTitle => '确定永久删除？';

  @override
  String deleteConfirmBody(String name) {
    return '“$name”将从加密保险库和云端永久删除。';
  }

  @override
  String get saveDecryptedTitle => '保存已解密文件';

  @override
  String downloadedSnackbar(String name) {
    return '已下载并解密：$name';
  }

  @override
  String transferUploading(String name, int percent) {
    return '正在加密并上传 $name ($percent%)';
  }

  @override
  String transferDownloading(String name, int percent) {
    return '正在下载并解密 $name ($percent%)';
  }

  @override
  String get viewerSubtitle => '内存中解密 • 关闭时立即擦除';

  @override
  String get viewerDecrypting => '正在安全解密...';

  @override
  String viewerError(String error) {
    return '无法解密预览：\n$error';
  }

  @override
  String viewerNoPreview(String mimeType, int bytes) {
    return '此文件类型（$mimeType）不支持内置预览。文件已解密并校验通过（$bytes 字节）。';
  }

  @override
  String get viewerSaveToDevice => '保存到设备';

  @override
  String viewerPdfVerified(int bytes) {
    return '已验证的 PDF 文档 • $bytes 字节';
  }

  @override
  String get viewerPdfTempNote => '隔离的临时缓存文件将在关闭时用零覆写并立即删除。';

  @override
  String get viewerExportPdf => '导出已解密 PDF';

  @override
  String get settingsTitle => '设置';

  @override
  String get biometricToggleTitle => '生物识别解锁';

  @override
  String get biometricToggleSupported =>
      '支持 Face ID、Touch ID、指纹或 Windows Hello。主密钥仅保存在硬件安全钥匙串中。';

  @override
  String get biometricToggleUnsupported => '此设备不支持或未配置生物识别。';

  @override
  String get autoLockTitle => '闲置自动锁定';

  @override
  String get autoLockSubtitle => '立即清除内存中的主密钥并销毁临时缓存。';

  @override
  String get autoLockNever => '从不';

  @override
  String get appearanceTitle => '外观';

  @override
  String get themeAuto => '自动';

  @override
  String get themeLight => '浅色';

  @override
  String get themeDark => '深色';

  @override
  String get syncSettingsTitle => '多设备同步';

  @override
  String get syncSettingsSubtitle =>
      '每次写入前检查 index.enc 的远端 ETag / 修改时间，并在返回前台时自动刷新。';

  @override
  String get syncAutoMerge => '自动合并';

  @override
  String get syncStrict => '严格模式';

  @override
  String get vaultIdTitle => '保险库 ID';

  @override
  String get cryptographyTitle => '加密算法';

  @override
  String get aboutSecurityTitle => '关于与安全';

  @override
  String get aboutSecuritySubtitle => '零知识架构、GNU GPLv3 许可证及 GitHub 仓库';

  @override
  String get lockVaultNow => '立即锁定保险库';

  @override
  String get disconnectCloudAccount => '断开云账户连接';

  @override
  String get aboutTagline => '100% 零知识云保险库 • 开源软件';

  @override
  String get aboutZkHeading => '100% 零知识架构';

  @override
  String get aboutZkBullet1 =>
      '无 ZKVdrive 服务器：应用仅在您的设备与您的云盘（Google Drive）之间直接通信。';

  @override
  String get aboutZkBullet2 => '全客户端加密：文件、文件名与目录树在上传前全部在本地加密。';

  @override
  String get aboutZkBullet3 => '本地 Argon2id 密钥派生：主密码永不离开您的设备。';

  @override
  String get aboutZkBullet4 =>
      '基于 libsodium 的 XChaCha20-Poly1305 与 64 KiB secretstream 流式加密。';

  @override
  String get aboutZkBullet5 => '仅限硬件钥匙串：启用生物识别时，主密钥绝不以明文写入磁盘。';

  @override
  String get aboutLicenseHeading => 'GNU GPLv3 自由软件许可证';

  @override
  String get aboutLicenseBullet1 =>
      'ZKVdrive 是依据 GNU General Public License v3.0 (GPLv3) 发布的自由软件。';

  @override
  String get aboutLicenseBullet2 => '源代码完全公开，可自由审计、修改并遵循 GPLv3 重新分发。';

  @override
  String get aboutGithubHeading => '源代码与安全漏洞报告';

  @override
  String get aboutOpenGithub => '打开 GitHub 仓库';

  @override
  String get aboutGithubCopied =>
      'GitHub 链接已复制：https://github.com/TMPJ-eng/ZKVdrive';

  @override
  String get googleClientIdMissing =>
      '请通过 --dart-define=GOOGLE_CLIENT_ID=... 配置 GOOGLE_CLIENT_ID 以启用 Google Drive OAuth PKCE。';

  @override
  String currentVersionLabel(String version) {
    return '版本 $version';
  }

  @override
  String get updatesSectionTitle => '更新';

  @override
  String get updatesManualOnlyNote =>
      'ZKVdrive 绝不会自动检查更新。点击下方按钮按需查询 GitHub Releases。';

  @override
  String get checkForUpdatesButton => '检查更新';

  @override
  String get checkingForUpdates => '正在查询 GitHub Releases...';

  @override
  String updateAvailableMessage(String version) {
    return 'GitHub Releases 上有新版本 ($version) 可用。';
  }

  @override
  String get downloadUpdateButton => '下载更新';

  @override
  String appUpToDateMessage(String version) {
    return 'ZKVdrive 已是最新版本 (v$version)。';
  }

  @override
  String get updateCheckError => '暂时无法检查更新，请检查网络连接。';

  @override
  String get aboutAndUpdatesChip => '更新与信息';

  @override
  String get savedAccountsHeading => '您的保险库与账户';

  @override
  String get addAnotherAccountHeading => '添加另一个云盘或保险库';

  @override
  String get localVaultTitle => '本地加密文件夹';

  @override
  String get localVaultSubtitle => '零配置 • 本地磁盘、外接 SSD、U 盘或 iCloud 文件夹';

  @override
  String get addGoogleDriveTitle => '连接 Google Drive 账户';

  @override
  String get accountNameLabel => '账户名称';

  @override
  String get googleClientIdHelper =>
      '只需粘贴一次您的 Google 桌面应用 OAuth Client ID 和 Client Secret（保存在本地，可供所有 Google Drive 账户复用）。即使使用 PKCE，Google 仍要求桌面应用同时提供两者。';

  @override
  String get connectGoogleButton => '使用 Google 登录';

  @override
  String get switchAccountAction => '切换账户 / 保险库';

  @override
  String get openSetupGuideButton => '分步配置教程（2 分钟）';

  @override
  String get googleGuideTitle => 'Google Drive 配置指南';

  @override
  String get googleGuideIntro =>
      '由于 ZKVdrive 没有任何后端服务器，您将使用自己的免费 Google OAuth 公开 Client ID 直连 Google Drive。只需配置一次，之后即可一键添加 1 个、2 个或任意多个 Google Drive 账户。';

  @override
  String get googleGuideStep1Title => '创建免费的 Google Cloud 项目';

  @override
  String get googleGuideStep1Body =>
      '打开 Google Cloud Console，登录并创建一个名为“ZKVdrive”的新项目（无需信用卡）。';

  @override
  String get googleGuideOpenCloudConsole => '在 Google Cloud 创建项目';

  @override
  String get googleGuideStep2Title => '启用 Google Drive API';

  @override
  String get googleGuideStep2Body =>
      '在 ZKVdrive 项目中打开 Google Drive API 页面，点击“启用 (Enable)”。';

  @override
  String get googleGuideOpenDriveApi => '打开 Google Drive API';

  @override
  String get googleGuideStep3Title => '配置 OAuth 同意屏幕';

  @override
  String get googleGuideStep3Body =>
      '选择“外部 (External)”，填写应用名称“ZKVdrive”和您的邮箱。在权限范围 (Scopes) 中仅添加下方的最小 drive.file 权限；在测试用户 (Test users) 中添加您要连接的所有 Gmail 邮箱。';

  @override
  String get googleGuideOpenConsentScreen => '打开 OAuth 同意屏幕';

  @override
  String get copyScopeTooltip => '复制权限范围';

  @override
  String get googleGuideStep4Title => '创建桌面端 OAuth 客户端 ID';

  @override
  String get googleGuideStep4Body =>
      '进入「凭据」→「创建凭据」→「OAuth 客户端 ID」→ 应用类型选择「桌面应用」(Desktop app)。请同时复制 Client ID（以 .apps.googleusercontent.com 结尾）和 Client Secret（以 GOCSPX- 开头）：Google 要求桌面应用同时提供两者。';

  @override
  String get googleGuideOpenCredentials => '打开凭据页面';

  @override
  String get googleGuideStep5Title => '一次性粘贴 Client ID 和 Client Secret';

  @override
  String get googleGuideStep5Body =>
      '将两者粘贴到下方并点击「保存并继续」。它们会保存在本地，供您的所有 Google Drive 账户使用。';

  @override
  String get googleGuideSaveAndContinue => '保存并继续';

  @override
  String get downloadAndInstallButton => '下载并安装';

  @override
  String get openOnGithubButton => '在 GitHub 上打开';

  @override
  String downloadingUpdateProgress(int percent) {
    return '正在下载 $percent%...';
  }

  @override
  String get verifyingUpdateChecksum => '正在校验 SHA-256 哈希...';

  @override
  String get updateReadyInstalled =>
      '更新已通过 SHA-256 校验并打开。请按安装程序替换 ZKVdrive —— 您的保险库和设置会完整保留。';

  @override
  String get updateOpenInstallerAgain => '重新打开安装程序';

  @override
  String updateDownloadFailed(String error) {
    return '更新下载或 SHA-256 校验失败：$error';
  }

  @override
  String get googleClientSecretLabel => 'Google OAuth Client Secret（桌面端）';

  @override
  String get googleGuideTestUsersWarning =>
      '重要：在「目标群体 (Audience) → 测试用户 (Test users)」中，您必须添加每一个要连接的 Gmail 邮箱地址，否则 Google 会拦截登录（403 错误）。';

  @override
  String get uploadFolderAction => '上传文件夹';

  @override
  String get restartToUpdateButton => '重启以完成更新';

  @override
  String updateReadyToRestart(String version) {
    return '更新 $version 已通过 SHA-256 校验并准备就绪。点击「重启」即可自动应用更新 —— 您的保险库和设置会完整保留。';
  }

  @override
  String get preparingUpdateInstall => '正在准备更新...';

  @override
  String get foldersSectionLabel => '文件夹';

  @override
  String get filesSectionLabel => '文件';

  @override
  String get gridViewTooltip => '网格视图';

  @override
  String get listViewTooltip => '列表视图';

  @override
  String storageUsedLabel(int count, String size) {
    return '$count 个加密文件 • $size';
  }

  @override
  String get multiSyncAction => '同步到其他保险库';

  @override
  String get multiSyncDialogTitle => '复制到其他保险库';

  @override
  String get multiSyncDialogSubtitle =>
      '选择一个或多个保险库（Google Drive、本地目录等），将此内容复制并用目标密钥重新加密。已存在且相同的文件会自动跳过。';

  @override
  String get multiSyncNoOtherVaults =>
      '请先添加另一个 Google Drive 或本地保险库，以跨多个网盘同步文件夹。';

  @override
  String get multiSyncLockedHint => '请在当前会话中先解锁一次该保险库';

  @override
  String multiSyncStartButton(int count) {
    return '立即同步 ($count)';
  }

  @override
  String multiSyncDoneSnackbar(int copied, int vaults, int skipped) {
    return '已将 $copied 个文件同步到 $vaults 个保险库（$skipped 个已是最新）。';
  }

  @override
  String get autoMirrorSectionTitle => '多保险库自动备份';

  @override
  String get autoMirrorSectionSubtitle =>
      '添加到此保险库的每个新文件或文件夹都会自动复制并用目标保险库的独立主密钥重新加密（删除操作不会同步到备份库）。';

  @override
  String get autoMirrorToggleInDialog => '同时将未来所有新文件自动同步到这些保险库';

  @override
  String autoMirrorActiveBadge(int count) {
    return '自动备份已开启 ($count)';
  }

  @override
  String get securityModeTitle => '安全模式';

  @override
  String get securityModeChillLabel => '轻松模式（日常）';

  @override
  String get securityModeUltraLabel => '极高安全';

  @override
  String get securityModeChillDesc =>
      'Google Drive 上依然 100% 零知识加密，但在本设备上直接打开文件，无需每次重复输入主密码（关闭自动锁定）。';

  @override
  String get securityModeUltraDesc =>
      '最高安全级别：绝不在本设备记住密钥，每次打开都要求输入主密码，并在闲置后自动锁定。';

  @override
  String get rememberOnThisDeviceLabel => '在此设备上保持解锁（轻松模式）';

  @override
  String get addWebDavTitle => '连接 WebDAV / Nextcloud';

  @override
  String get webDavUrlLabel => '服务器地址 (HTTPS)';

  @override
  String get webDavUsernameLabel => '用户名';

  @override
  String get webDavPasswordLabel => '密码或应用专用密码';

  @override
  String get webDavHelper =>
      '兼容 Nextcloud（/remote.php/dav/files/用户名/）、ownCloud、群晖 NAS、kDrive、Koofr 或任意 WebDAV 服务器。密码仅保存在系统安全钥匙串中。';
}
