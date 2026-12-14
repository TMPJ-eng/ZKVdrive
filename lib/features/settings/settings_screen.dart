import 'package:material_ui/material_ui.dart';

import '../../app/vault_app_controller.dart';
import '../../core/vault/vault.dart';
import 'about_security_screen.dart';

/// Settings panel for appearance, biometric unlock, auto-lock inactivity
/// timeout, multi-device conflict strategy, vault crypto info, and About.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.controller});

  final VaultAppController controller;

  static const List<({String label, Duration? duration})> _autoLockOptions = [
    (label: '1 min', duration: Duration(minutes: 1)),
    (label: '5 min', duration: Duration(minutes: 5)),
    (label: '15 min', duration: Duration(minutes: 15)),
    (label: '30 min', duration: Duration(minutes: 30)),
    (label: 'Jamais', duration: null),
  ];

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

        // Security: Biometric unlock + Auto-lock
        Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SwitchListTile(
                key: const Key('biometric_toggle_switch'),
                secondary: const Icon(Icons.fingerprint_rounded),
                title: const Text('Déverrouillage biométrique'),
                subtitle: Text(
                  controller.biometricSupported
                      ? 'Face ID, Touch ID, empreinte ou Windows Hello. '
                          'Clé maître stockée uniquement dans le trousseau matériel.'
                      : 'Biométrie non disponible ou non configurée sur cet appareil.',
                ),
                value: controller.biometricEnabled,
                onChanged: controller.biometricSupported
                    ? (val) => controller.setBiometricUnlockEnabled(val)
                    : null,
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.timer_outlined, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Verrouillage automatique après inactivité',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Efface immédiatement la clé maître en mémoire et purge le cache temporaire.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final opt in _autoLockOptions)
                          ChoiceChip(
                            label: Text(opt.label),
                            selected:
                                controller.autoLockDuration == opt.duration,
                            onSelected: (_) =>
                                controller.setAutoLockDuration(opt.duration),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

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
                  'Vérification de l\'ETag / date distante de index.enc avant chaque écriture '
                  'et rafraîchissement automatique au retour au premier plan.',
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

        // Crypto info & About screen link
        Card(
          child: Column(
            children: [
              if (config != null) ...[
                ListTile(
                  leading: const Icon(Icons.key_rounded),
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
                const Divider(height: 1),
              ],
              ListTile(
                key: const Key('open_about_security_button'),
                leading: const Icon(Icons.info_outline_rounded),
                title: const Text('À propos & Sécurité'),
                subtitle: const Text(
                  'Fonctionnement zero-knowledge, GNU GPLv3 et dépôt GitHub',
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const AboutSecurityScreen(),
                    ),
                  );
                },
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
