import 'package:material_ui/material_ui.dart';

import '../../app/vault_app_controller.dart';
import '../../core/vault/vault.dart';

/// Settings panel for theme, multi-device conflict strategy, vault crypto info,
/// locking, and disconnecting the cloud provider.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.controller});

  final VaultAppController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final config = controller.vaultManager?.config;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Paramètres',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 16),

        // Theme preference
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Apparence',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                SegmentedButton<ThemeMode>(
                  segments: const [
                    ButtonSegment(
                      value: ThemeMode.system,
                      label: Text('Auto'),
                      icon: Icon(Icons.brightness_auto_outlined),
                    ),
                    ButtonSegment(
                      value: ThemeMode.light,
                      label: Text('Clair'),
                      icon: Icon(Icons.light_mode_outlined),
                    ),
                    ButtonSegment(
                      value: ThemeMode.dark,
                      label: Text('Sombre'),
                      icon: Icon(Icons.dark_mode_outlined),
                    ),
                  ],
                  selected: {controller.themeMode},
                  onSelectionChanged: (sel) => controller.setThemeMode(sel.first),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Multi-device conflict strategy
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Synchronisation multi-appareils',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Vérification de l\'ETag / date distante de index.enc avant chaque écriture.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                SegmentedButton<VaultConflictStrategy>(
                  segments: const [
                    ButtonSegment(
                      value: VaultConflictStrategy.pullAndMerge,
                      label: Text('Fusion auto'),
                      icon: Icon(Icons.merge_rounded),
                    ),
                    ButtonSegment(
                      value: VaultConflictStrategy.failOnConflict,
                      label: Text('Strict'),
                      icon: Icon(Icons.gpp_maybe_outlined),
                    ),
                  ],
                  selected: {controller.conflictStrategy},
                  onSelectionChanged: (sel) =>
                      controller.setConflictStrategy(sel.first),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Crypto info
        if (config != null)
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.fingerprint_rounded),
                  title: const Text('Identifiant du coffre'),
                  subtitle: Text(
                    config.vaultId,
                    style: const TextStyle(fontFamily: 'monospace'),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.security_rounded),
                  title: const Text('Cryptographie'),
                  subtitle: Text(
                    'Schéma v${config.version} • Argon2id (${config.kdf.algorithm}) • XChaCha20-Poly1305',
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 16),

        // Security actions
        FilledButton.tonalIcon(
          onPressed: () => controller.lockVault(),
          icon: const Icon(Icons.lock_rounded),
          label: const Text('Verrouiller le coffre maintenant'),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => controller.disconnectCloud(),
          icon: Icon(Icons.logout_rounded, color: scheme.error),
          label: Text(
            'Déconnecter le compte cloud',
            style: TextStyle(color: scheme.error),
          ),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
      ],
    );
  }
}
