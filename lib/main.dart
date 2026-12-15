import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sodium_libs/sodium_libs_sumo.dart';

import 'app/account_profile.dart';
import 'app/app_theme.dart';
import 'app/desktop_oauth_loopback.dart';
import 'app/secure_temp_cache.dart';
import 'app/vault_app_controller.dart';
import 'core/crypto/crypto.dart';
import 'core/storage/storage.dart';
import 'features/auth/auth_screen.dart';
import 'features/auth/google_setup_guide_screen.dart';
import 'features/explorer/explorer_screen.dart';
import 'features/onboarding/create_vault_screen.dart';
import 'features/onboarding/unlock_vault_screen.dart';
import 'l10n/app_localizations.dart';

/// Optional Google OAuth Client ID injected at build time via:
/// `--dart-define=GOOGLE_CLIENT_ID=<your-public-pkce-client-id>`
const String _bundledGoogleClientId = String.fromEnvironment('GOOGLE_CLIENT_ID');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SecureTempCache.purgeOrphanedCaches();
  final sodium = await SodiumSumoInit.init();
  final crypto = VaultCryptoEngine(sodium);
  final controller = VaultAppController(sodium: sodium, crypto: crypto);
  await controller.loadSavedPreferences();
  runApp(ZKVdriveApp(controller: controller));
}

/// Root widget of ZKVdrive supporting:
/// - Multi-account vaults (multiple Google Drive accounts + local encrypted folders)
/// - 8 languages (en, fr, ar with RTL, es, zh, pt, de, hi) with system auto-detection
/// - Automatic light/dark theming
/// - Inactivity auto-lock & automatic foreground refresh
class ZKVdriveApp extends StatefulWidget {
  const ZKVdriveApp({
    super.key,
    required this.controller,
    this.onConnectGoogleDrive,
    this.enableDesktopDrop = true,
  });

  final VaultAppController controller;
  final GoogleDriveConnectHandler? onConnectGoogleDrive;
  final bool enableDesktopDrop;

  @override
  State<ZKVdriveApp> createState() => _ZKVdriveAppState();
}

class _ZKVdriveAppState extends State<ZKVdriveApp> with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  AppStage? _lastStage;

  @override
  void initState() {
    super.initState();
    _lastStage = widget.controller.stage;
    widget.controller.addListener(_onControllerChanged);
    WidgetsBinding.instance.addObserver(this);
  }

  void _onControllerChanged() {
    final stage = widget.controller.stage;
    // When transitioning out of unlocked (e.g. inactivity auto-lock or manual
    // lock), immediately pop any pushed routes such as SecureViewerScreen so
    // decrypted previews can never remain visible on top of UnlockVaultScreen.
    if (_lastStage == AppStage.unlocked && stage != AppStage.unlocked) {
      _navigatorKey.currentState?.popUntil((route) => route.isFirst);
    }
    _lastStage = stage;
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.controller.handleAppResumed();
    }
  }

  String _effectiveGoogleClientId(VaultAppController ctrl, [AccountProfile? acc]) {
    if (acc?.googleClientId != null && acc!.googleClientId!.isNotEmpty) {
      return acc.googleClientId!;
    }
    if (ctrl.savedGoogleClientId != null && ctrl.savedGoogleClientId!.isNotEmpty) {
      return ctrl.savedGoogleClientId!;
    }
    return _bundledGoogleClientId;
  }

  String _effectiveGoogleClientSecret(
    VaultAppController ctrl, [
    AccountProfile? acc,
  ]) {
    if (acc?.googleClientSecret != null && acc!.googleClientSecret!.isNotEmpty) {
      return acc.googleClientSecret!;
    }
    if (ctrl.savedGoogleClientSecret != null &&
        ctrl.savedGoogleClientSecret!.isNotEmpty) {
      return ctrl.savedGoogleClientSecret!;
    }
    return '';
  }

  Future<void> _defaultAddGoogleDriveAccount(
    BuildContext context,
    VaultAppController ctrl,
  ) async {
    final existingClientId = _effectiveGoogleClientId(ctrl);
    final existingClientSecret = _effectiveGoogleClientSecret(ctrl);
    final nextIndex = ctrl.accounts
            .where((a) => a.providerType == AccountProviderType.googleDrive)
            .length +
        1;

    final result = await showDialog<
        ({String label, String clientId, String clientSecret})>(
      context: context,
      builder: (_) => _GoogleDriveSetupDialog(
        defaultLabel: 'Google Drive $nextIndex',
        initialClientId: existingClientId,
        initialClientSecret: existingClientSecret,
        needsClientId: existingClientId.isEmpty,
      ),
    );
    if (result == null || result.clientId.trim().isEmpty) return;

    await ctrl.saveDefaultGoogleClientId(
      result.clientId.trim(),
      clientSecret: result.clientSecret.trim(),
    );
    final profile = await ctrl.addGoogleDriveAccount(
      label: result.label,
      clientId: result.clientId.trim(),
      clientSecret: result.clientSecret.trim(),
    );

    if (!context.mounted) return;
    await _openAccount(context, ctrl, profile);
  }

  Future<void> _defaultAddLocalFolderVault(
    BuildContext context,
    VaultAppController ctrl,
  ) async {
    final dirUri = await FilePicker.pickDirectory();
    if (dirUri == null || dirUri.scheme != 'file') return;
    final dirPath = dirUri.toFilePath();
    if (dirPath.isEmpty) return;

    final folderName = dirPath.split(RegExp(r'[/\\]')).where((s) => s.isNotEmpty).last;
    final profile = await ctrl.addLocalFolderAccount(
      label: folderName,
      folderPath: dirPath,
    );
    if (!context.mounted) return;
    await _openAccount(context, ctrl, profile);
  }

  Future<void> _defaultAddWebDavAccount(
    BuildContext context,
    VaultAppController ctrl,
  ) async {
    final nextIndex = ctrl.accounts
            .where((a) => a.providerType == AccountProviderType.webDav)
            .length +
        1;
    final result = await showDialog<
        ({String label, String url, String username, String password})>(
      context: context,
      builder: (_) => _WebDavSetupDialog(
        defaultLabel: 'Nextcloud / WebDAV $nextIndex',
      ),
    );
    if (result == null || result.url.trim().isEmpty) return;

    final profile = await ctrl.addWebDavAccount(
      label: result.label,
      url: result.url.trim(),
      username: result.username.trim(),
      password: result.password,
    );
    if (!context.mounted) return;
    await _openAccount(context, ctrl, profile);
  }

  Future<void> _openAccount(
    BuildContext context,
    VaultAppController ctrl,
    AccountProfile account,
  ) async {
    // Instant 1-click switch if this vault is already unlocked in RAM for the
    // current session (zero password re-entry, zero network wait).
    if (ctrl.trySwitchToUnlockedAccount(account)) {
      return;
    }

    if (account.providerType == AccountProviderType.localFolder) {
      final path = account.localFolderPath;
      if (path == null || path.isEmpty) return;
      await ctrl.connectProvider(
        LocalFolderStorageProvider(rootDirectoryPath: path),
        account: account,
      );
      return;
    }

    if (account.providerType == AccountProviderType.webDav) {
      final rawUrl = account.webDavUrl;
      if (rawUrl == null || rawUrl.isEmpty) return;
      final password = (await ctrl.readWebDavPassword(account.id)) ?? '';
      try {
        final provider = WebDavStorageProvider(
          baseUrl: Uri.parse(rawUrl),
          username: account.webDavUsername ?? '',
          password: password,
        );
        await ctrl.connectProvider(provider, account: account);
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString())),
          );
        }
      }
      return;
    }

    final clientId = _effectiveGoogleClientId(ctrl, account);
    if (clientId.isEmpty) {
      await _defaultAddGoogleDriveAccount(context, ctrl);
      return;
    }

    final clientSecret = _effectiveGoogleClientSecret(ctrl, account);
    final provider = await DesktopOAuthLoopback.createGoogleDriveProvider(
      accountId: account.id,
      clientId: clientId,
      clientSecret: clientSecret.isEmpty ? null : clientSecret,
    );
    await ctrl.connectProvider(provider, account: account);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => widget.controller.recordUserActivity(),
      onPointerSignal: (_) => widget.controller.recordUserActivity(),
      child: ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) {
          return MaterialApp(
            navigatorKey: _navigatorKey,
            title: 'ZKVdrive',
            debugShowCheckedModeBanner: false,
            theme: ZkvAppTheme.light(),
            darkTheme: ZkvAppTheme.dark(),
            themeMode: widget.controller.themeMode,
            locale: widget.controller.locale,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            localeResolutionCallback: (deviceLocale, supportedLocales) {
              if (deviceLocale != null) {
                for (final supported in supportedLocales) {
                  if (supported.languageCode == deviceLocale.languageCode) {
                    return supported;
                  }
                }
              }
              return const Locale('en');
            },
            home: switch (widget.controller.stage) {
              AppStage.auth => AuthScreen(
                  controller: widget.controller,
                  onConnectGoogleDrive:
                      widget.onConnectGoogleDrive ?? _defaultAddGoogleDriveAccount,
                  onOpenAccount: _openAccount,
                  onConnectLocalFolder: _defaultAddLocalFolderVault,
                  onConnectWebDav: _defaultAddWebDavAccount,
                ),
              AppStage.checkingVault => Builder(
                  builder: (ctx) => Scaffold(
                    body: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const CircularProgressIndicator(),
                          const SizedBox(height: 16),
                          Text(AppLocalizations.of(ctx).checkingVault),
                        ],
                      ),
                    ),
                  ),
                ),
              AppStage.createVault =>
                CreateVaultScreen(controller: widget.controller),
              AppStage.unlockVault =>
                UnlockVaultScreen(controller: widget.controller),
              AppStage.unlocked => ExplorerScreen(
                  controller: widget.controller,
                  enableDesktopDrop: widget.enableDesktopDrop,
                  onSwitchToAccount: (account) =>
                      _openAccount(context, widget.controller, account),
                ),
            },
          );
        },
      ),
    );
  }
}

class _GoogleDriveSetupDialog extends StatefulWidget {
  const _GoogleDriveSetupDialog({
    required this.defaultLabel,
    required this.initialClientId,
    required this.initialClientSecret,
    required this.needsClientId,
  });

  final String defaultLabel;
  final String initialClientId;
  final String initialClientSecret;
  final bool needsClientId;

  @override
  State<_GoogleDriveSetupDialog> createState() =>
      _GoogleDriveSetupDialogState();
}

class _GoogleDriveSetupDialogState extends State<_GoogleDriveSetupDialog> {
  late final TextEditingController _labelCtrl;
  late final TextEditingController _clientIdCtrl;
  late final TextEditingController _clientSecretCtrl;

  @override
  void initState() {
    super.initState();
    _labelCtrl = TextEditingController(text: widget.defaultLabel);
    _clientIdCtrl = TextEditingController(text: widget.initialClientId);
    _clientSecretCtrl = TextEditingController(text: widget.initialClientSecret);
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    _clientIdCtrl.dispose();
    _clientSecretCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final canConnect = _clientIdCtrl.text.trim().isNotEmpty;

    return AlertDialog(
      title: Text(l10n.addGoogleDriveTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _labelCtrl,
              decoration: InputDecoration(
                labelText: l10n.accountNameLabel,
                hintText: 'Google Drive Perso',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _clientIdCtrl,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Google OAuth Client ID (PKCE)',
                hintText: 'xxxx.apps.googleusercontent.com',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _clientSecretCtrl,
              obscureText: true,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: l10n.googleClientSecretLabel,
                hintText: 'GOCSPX-...',
              ),
            ),
            if (widget.needsClientId) ...[
              const SizedBox(height: 10),
              Text(
                l10n.googleClientIdHelper,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ],
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                key: const Key('open_google_setup_guide_button'),
                onPressed: () async {
                  final returned = await Navigator.of(context)
                      .push<({String clientId, String clientSecret})>(
                    MaterialPageRoute<({String clientId, String clientSecret})>(
                      builder: (_) => GoogleSetupGuideScreen(
                        initialClientId: _clientIdCtrl.text.trim(),
                        initialClientSecret: _clientSecretCtrl.text.trim(),
                      ),
                    ),
                  );
                  if (returned != null &&
                      returned.clientId.isNotEmpty &&
                      mounted) {
                    setState(() {
                      _clientIdCtrl.text = returned.clientId;
                      if (returned.clientSecret.isNotEmpty) {
                        _clientSecretCtrl.text = returned.clientSecret;
                      }
                    });
                  }
                },
                icon: const Icon(Icons.menu_book_rounded, size: 18),
                label: Text(l10n.openSetupGuideButton),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancelAction),
        ),
        FilledButton.icon(
          onPressed: canConnect
              ? () => Navigator.of(context).pop((
                    label: _labelCtrl.text.trim(),
                    clientId: _clientIdCtrl.text.trim(),
                    clientSecret: _clientSecretCtrl.text.trim(),
                  ))
              : null,
          icon: const Icon(Icons.login_rounded),
          label: Text(l10n.connectGoogleButton),
        ),
      ],
    );
  }
}

class _WebDavSetupDialog extends StatefulWidget {
  const _WebDavSetupDialog({required this.defaultLabel});

  final String defaultLabel;

  @override
  State<_WebDavSetupDialog> createState() => _WebDavSetupDialogState();
}

class _WebDavSetupDialogState extends State<_WebDavSetupDialog> {
  late final TextEditingController _labelCtrl;
  final _urlCtrl = TextEditingController();
  final _userCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    _labelCtrl = TextEditingController(text: widget.defaultLabel);
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    _urlCtrl.dispose();
    _userCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final urlText = _urlCtrl.text.trim();
    final canConnect = urlText.startsWith('https://') ||
        urlText.startsWith('http://');

    return AlertDialog(
      title: Text(l10n.addWebDavTitle),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _labelCtrl,
                decoration: InputDecoration(
                  labelText: l10n.accountNameLabel,
                  hintText: 'Nextcloud / NAS Synology',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('webdav_url_field'),
                controller: _urlCtrl,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: l10n.webDavUrlLabel,
                  hintText: 'https://cloud.example.com/remote.php/dav/files/user/',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('webdav_username_field'),
                controller: _userCtrl,
                decoration: InputDecoration(
                  labelText: l10n.webDavUsernameLabel,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('webdav_password_field'),
                controller: _passCtrl,
                obscureText: _obscurePassword,
                decoration: InputDecoration(
                  labelText: l10n.webDavPasswordLabel,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                l10n.webDavHelper,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancelAction),
        ),
        FilledButton.icon(
          key: const Key('webdav_connect_button'),
          onPressed: canConnect
              ? () => Navigator.of(context).pop((
                    label: _labelCtrl.text.trim(),
                    url: _urlCtrl.text.trim(),
                    username: _userCtrl.text.trim(),
                    password: _passCtrl.text,
                  ))
              : null,
          icon: const Icon(Icons.dns_rounded),
          label: Text(l10n.saveAction),
        ),
      ],
    );
  }
}
