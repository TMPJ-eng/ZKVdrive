import 'package:material_ui/material_ui.dart';

import '../../app/vault_app_controller.dart';

/// Callback triggered when the user chooses Google Drive OAuth connection.
typedef GoogleDriveConnectHandler = Future<void> Function(
  BuildContext context,
  VaultAppController controller,
);

/// Home / Cloud Provider Connection screen.
///
/// Displays ZKVdrive's zero-knowledge positioning and lets the user pick a
/// cloud storage provider (Google Drive active; OneDrive, Dropbox, WebDAV
/// marked as "Bientôt").
class AuthScreen extends StatelessWidget {
  const AuthScreen({
    super.key,
    required this.controller,
    required this.onConnectGoogleDrive,
  });

  final VaultAppController controller;
  final GoogleDriveConnectHandler onConnectGoogleDrive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Logo & App Title
                  Center(
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Icon(
                        Icons.enhanced_encryption_rounded,
                        size: 38,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'ZKVdrive',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Coffre-fort chiffré 100 % zero-knowledge sur votre propre cloud. '
                    'Aucun serveur intermédiaire, clé dérivée localement.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 28),

                  if (controller.errorMessage != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: scheme.errorContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.error_outline, color: scheme.onErrorContainer),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              controller.errorMessage!,
                              style: TextStyle(color: scheme.onErrorContainer),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  Text(
                    'Choisissez votre stockage cloud',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Active provider: Google Drive
                  _ProviderCard(
                    title: 'Google Drive',
                    subtitle: 'OAuth 2.0 PKCE • Accès limité à ZKVdrive_Vault/',
                    icon: Icons.add_to_drive_rounded,
                    enabled: !controller.isBusy,
                    badge: controller.isBusy ? null : 'Actif',
                    isLoading: controller.isBusy,
                    onTap: () => onConnectGoogleDrive(context, controller),
                  ),
                  const SizedBox(height: 10),

                  // Upcoming providers
                  const _ProviderCard(
                    title: 'Microsoft OneDrive',
                    subtitle: 'Stockage personnel & professionnel',
                    icon: Icons.cloud_outlined,
                    enabled: false,
                    badge: 'Bientôt',
                  ),
                  const SizedBox(height: 10),
                  const _ProviderCard(
                    title: 'Dropbox',
                    subtitle: 'Synchronisation chiffrée de bout en bout',
                    icon: Icons.inventory_2_outlined,
                    enabled: false,
                    badge: 'Bientôt',
                  ),
                  const SizedBox(height: 10),
                  const _ProviderCard(
                    title: 'WebDAV / Nextcloud',
                    subtitle: 'Serveur auto-hébergé compatible WebDAV',
                    icon: Icons.dns_outlined,
                    enabled: false,
                    badge: 'Bientôt',
                  ),

                  const SizedBox(height: 24),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        size: 16,
                        color: scheme.onSurfaceVariant,
                      ),
                      Text(
                        'Argon2id • XChaCha20-Poly1305 • GNU GPLv3',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProviderCard extends StatelessWidget {
  const _ProviderCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.enabled,
    this.badge,
    this.isLoading = false,
    this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool enabled;
  final String? badge;
  final bool isLoading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: Opacity(
          opacity: enabled || isLoading ? 1.0 : 0.58,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: enabled
                        ? scheme.primaryContainer
                        : scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    icon,
                    color: enabled
                        ? scheme.onPrimaryContainer
                        : scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isLoading)
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else if (badge != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: enabled
                          ? scheme.primary.withValues(alpha: 0.12)
                          : scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      badge!,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: enabled ? scheme.primary : scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
