import 'package:material_ui/material_ui.dart';
import 'package:sodium_libs/sodium_libs_sumo.dart';

import 'app/app_theme.dart';
import 'app/vault_app_controller.dart';
import 'core/crypto/crypto.dart';
import 'core/storage/storage.dart';
import 'features/auth/auth_screen.dart';
import 'features/explorer/explorer_screen.dart';
import 'features/onboarding/create_vault_screen.dart';
import 'features/onboarding/unlock_vault_screen.dart';
import 'l10n/app_localizations.dart';

/// Optional Google OAuth Client ID injected at build time via:
/// `--dart-define=GOOGLE_CLIENT_ID=<your-public-pkce-client-id>`
const String _googleClientId = String.fromEnvironment('GOOGLE_CLIENT_ID');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final sodium = await SodiumSumoInit.init();
  final crypto = VaultCryptoEngine(sodium);
  final controller = VaultAppController(sodium: sodium, crypto: crypto);
  await controller.loadSavedLocale();
  runApp(ZKVdriveApp(controller: controller));
}

/// Root widget of ZKVdrive supporting:
/// - 8 languages (en, fr, ar with RTL, es, zh, pt, de, hi) with system auto-detection
/// - Automatic light/dark theming
/// - Inactivity auto-lock via root pointer/interaction listener
/// - Automatic foreground refresh (`AppLifecycleState.resumed`)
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
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.controller.handleAppResumed();
    }
  }

  Future<void> _defaultGoogleDriveConnect(
    BuildContext context,
    VaultAppController ctrl,
  ) async {
    if (_googleClientId.isEmpty) {
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.googleClientIdMissing)),
      );
      return;
    }

    final oauth = GoogleOAuthPkceClient(
      clientId: _googleClientId,
      redirectUri: Uri.parse('http://127.0.0.1:8765/oauth2redirect'),
      authorizer: (authUrl, redirectUri) async {
        throw const StorageAuthException(
          'OAuth browser callback not wired for this platform target yet.',
        );
      },
    );
    await ctrl.connectProvider(GoogleDriveProvider(oauthClient: oauth));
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
                      widget.onConnectGoogleDrive ?? _defaultGoogleDriveConnect,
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
                ),
            },
          );
        },
      ),
    );
  }
}
