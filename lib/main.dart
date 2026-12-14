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

/// Optional Google OAuth Client ID injected at build time via:
/// `--dart-define=GOOGLE_CLIENT_ID=<your-public-pkce-client-id>`
const String _googleClientId = String.fromEnvironment('GOOGLE_CLIENT_ID');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final sodium = await SodiumSumoInit.init();
  final crypto = VaultCryptoEngine(sodium);
  final controller = VaultAppController(crypto: crypto);
  runApp(ZKVdriveApp(controller: controller));
}

/// Root widget of ZKVdrive supporting automatic light/dark theming and
/// stage-based navigation (Auth -> Create/Unlock -> Adaptive Explorer).
class ZKVdriveApp extends StatelessWidget {
  const ZKVdriveApp({
    super.key,
    required this.controller,
    this.onConnectGoogleDrive,
    this.enableDesktopDrop = true,
  });

  final VaultAppController controller;
  final GoogleDriveConnectHandler? onConnectGoogleDrive;
  final bool enableDesktopDrop;

  Future<void> _defaultGoogleDriveConnect(
    BuildContext context,
    VaultAppController ctrl,
  ) async {
    if (_googleClientId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Configurez GOOGLE_CLIENT_ID via --dart-define=GOOGLE_CLIENT_ID=... '
            'pour activer la connexion Google Drive OAuth PKCE.',
          ),
        ),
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
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return MaterialApp(
          title: 'ZKVdrive',
          debugShowCheckedModeBanner: false,
          theme: ZkvAppTheme.light(),
          darkTheme: ZkvAppTheme.dark(),
          themeMode: controller.themeMode,
          home: switch (controller.stage) {
            AppStage.auth => AuthScreen(
                controller: controller,
                onConnectGoogleDrive:
                    onConnectGoogleDrive ?? _defaultGoogleDriveConnect,
              ),
            AppStage.checkingVault => const Scaffold(
                body: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 16),
                      Text('Vérification de ZKVdrive_Vault/...'),
                    ],
                  ),
                ),
              ),
            AppStage.createVault => CreateVaultScreen(controller: controller),
            AppStage.unlockVault => UnlockVaultScreen(controller: controller),
            AppStage.unlocked => ExplorerScreen(
                controller: controller,
                enableDesktopDrop: enableDesktopDrop,
              ),
          },
        );
      },
    );
  }
}
