import 'package:material_ui/material_ui.dart';

import '../../app/locale_preferences.dart';
import '../../app/account_profile.dart';
import '../../app/vault_app_controller.dart';
import '../../core/vault/vault.dart';
import '../../l10n/app_localizations.dart';
import 'about_security_screen.dart';

/// Settings panel for language, appearance, biometric unlock, auto-lock
/// inactivity timeout, multi-device conflict strategy, crypto info, and About.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.controller});

  final VaultAppController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final config = controller.vaultManager?.config;

    final autoLockOptions = <({String label, Duration? duration})>[
      (label: '1 min', duration: const Duration(minutes: 1)),
      (label: '5 min', duration: const Duration(minutes: 5)),
      (label: '15 min', duration: const Duration(minutes: 15)),
      (label: '30 min', duration: const Duration(minutes: 30)),
      (label: l10n.autoLockNever, duration: null),
    ];

    final currentLangCode = controller.locale?.languageCode ?? 'system';

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          l10n.settingsTitle,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 16),

        // Language selector
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.language_rounded, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.languageLabel,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: const Key('settings_language_dropdown'),
                  initialValue: currentLangCode,
                  items: [
                    DropdownMenuItem<String>(
                      value: 'system',
                      child: Text(l10n.systemDefaultLanguage),
                    ),
                    for (final lang in kSupportedLanguages)
                      DropdownMenuItem<String>(
                        value: lang.code,
                        child: Text(lang.nativeName),
                      ),
                  ],
                  onChanged: (value) {
                    if (value == null || value == 'system') {
                      controller.setLocale(null);
                    } else {
                      controller.setLocale(Locale(value));
                    }
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Security mode: Chill (Everyday) vs Ultra-Secure
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      controller.securityMode == VaultSecurityMode.chill
                          ? Icons.beach_access_rounded
                          : Icons.shield_rounded,
                      color: scheme.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.securityModeTitle,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SegmentedButton<VaultSecurityMode>(
                  key: const Key('settings_security_mode_selector'),
                  segments: [
                    ButtonSegment(
                      value: VaultSecurityMode.chill,
                      label: Text(l10n.securityModeChillLabel),
                      icon: const Icon(Icons.lock_open_rounded),
                    ),
                    ButtonSegment(
                      value: VaultSecurityMode.ultraSecure,
                      label: Text(l10n.securityModeUltraLabel),
                      icon: const Icon(Icons.shield_outlined),
                    ),
                  ],
                  selected: {controller.securityMode},
                  onSelectionChanged: (set) =>
                      controller.setSecurityMode(set.first),
                ),
                const SizedBox(height: 10),
                Text(
                  controller.securityMode == VaultSecurityMode.chill
                      ? l10n.securityModeChillDesc
                      : l10n.securityModeUltraDesc,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Security: Biometric unlock + Auto-lock
        Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SwitchListTile(
                key: const Key('biometric_toggle_switch'),
                secondary: const Icon(Icons.fingerprint_rounded),
                title: Text(l10n.biometricToggleTitle),
                subtitle: Text(
                  controller.biometricSupported
                      ? l10n.biometricToggleSupported
                      : l10n.biometricToggleUnsupported,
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
                            l10n.autoLockTitle,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.autoLockSubtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final opt in autoLockOptions)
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

        // Performance: RAM / Upload chunk size selector (8 MiB -> 2 GiB)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.speed_rounded,
                      color: scheme.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Vitesse d\'envoi & Mémoire tampon (RAM)',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Taille de chaque bloc chiffré envoyé à Google Drive (8 Mo à 2 Go). '
                  'Plus le bloc est grand, moins il y a de requêtes réseau sur les gros fichiers '
                  '(0 % de perte de confidentialité). Les petits fichiers n\'utilisent que leur taille réelle en RAM.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final preset in const [
                      (label: '8 Mo', bytes: 8 * 1024 * 1024),
                      (label: '16 Mo (Défaut)', bytes: 16 * 1024 * 1024),
                      (label: '64 Mo', bytes: 64 * 1024 * 1024),
                      (label: '128 Mo', bytes: 128 * 1024 * 1024),
                      (label: '256 Mo', bytes: 256 * 1024 * 1024),
                      (label: '512 Mo', bytes: 512 * 1024 * 1024),
                      (label: '1 Go', bytes: 1024 * 1024 * 1024),
                      (label: '2 Go', bytes: 2 * 1024 * 1024 * 1024),
                    ])
                      ChoiceChip(
                        key: Key('upload_chunk_${preset.bytes}'),
                        label: Text(preset.label),
                        selected: controller.uploadChunkSizeBytes == preset.bytes,
                        onSelected: (_) =>
                            controller.setUploadChunkSizeBytes(preset.bytes),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(height: 1),
                const SizedBox(height: 14),
                Text(
                  'Fichiers envoyés en parallèle',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Nombre de fichiers chiffrés et envoyés simultanément lors de l\'import d\'un dossier '
                  '(chaque fichier reste enregistré individuellement dans l\'index).',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final preset in const [
                      (label: '1', count: 1),
                      (label: '2', count: 2),
                      (label: '4 (Défaut)', count: 4),
                      (label: '8', count: 8),
                      (label: '12', count: 12),
                      (label: '16', count: 16),
                      (label: '32 (Extrême)', count: 32),
                    ])
                      ChoiceChip(
                        key: Key('parallel_uploads_${preset.count}'),
                        label: Text(preset.label),
                        selected: controller.parallelUploads == preset.count,
                        onSelected: (_) =>
                            controller.setParallelUploads(preset.count),
                      ),
                  ],
                ),
                if (controller.parallelUploads >= 12) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: Colors.amber.shade700.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          color: Colors.amber.shade800,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Attention (${controller.parallelUploads} fichiers simultanés) : '
                            'un parallélisme très élevé multiplie la RAM utilisée '
                            '(${controller.parallelUploads} × taille de bloc) et peut déclencher '
                            'des blocages temporaires de Google Drive (erreur 429 / 403 rate limit) '
                            'sur les dossiers de mini-fichiers. Conseillé : 4 à 8 sur Google Drive, '
                            '12 à 32 plutôt sur NAS WebDAV ou dossier local.',
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Automatic multi-vault backup (Drive 1 -> Drive 2 + Local 3, etc.)
        if (controller.activeAccount != null) ...[
          Builder(
            builder: (_) {
              final active = controller.activeAccount!;
              final others = controller.accounts
                  .where((a) => a.id != active.id)
                  .toList();
              final enabledTargets = controller.activeAutoMirrorTargets;
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.cloud_sync_rounded,
                            color: scheme.primary,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              l10n.autoMirrorSectionTitle,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (enabledTargets.isNotEmpty)
                            Chip(
                              label: Text(
                                l10n.autoMirrorActiveBadge(
                                  enabledTargets.length,
                                ),
                                style: theme.textTheme.labelSmall,
                              ),
                              visualDensity: VisualDensity.compact,
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        l10n.autoMirrorSectionSubtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (others.isEmpty)
                        Text(
                          l10n.multiSyncNoOtherVaults,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        )
                      else
                        for (final target in others)
                          SwitchListTile(
                            key: Key('auto_mirror_switch_${target.id}'),
                            contentPadding: EdgeInsets.zero,
                            secondary: Icon(
                              switch (target.providerType) {
                                AccountProviderType.googleDrive =>
                                  Icons.add_to_drive_rounded,
                                AccountProviderType.webDav => Icons.dns_rounded,
                                AccountProviderType.localFolder =>
                                  Icons.folder_special_rounded,
                              },
                            ),
                            title: Text(target.label),
                            subtitle: Text(
                              switch (target.providerType) {
                                AccountProviderType.googleDrive =>
                                  'Google Drive',
                                AccountProviderType.webDav =>
                                  target.webDavUrl ?? 'WebDAV / Nextcloud',
                                AccountProviderType.localFolder =>
                                  target.localFolderPath ??
                                      l10n.localVaultTitle,
                              },
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            value: enabledTargets.contains(target.id),
                            onChanged: (enabled) async {
                              final next = enabled
                                  ? {...enabledTargets, target.id}.toList()
                                  : enabledTargets
                                      .where((id) => id != target.id)
                                      .toList();
                              await controller.setAutoMirrorTargets(
                                active.id,
                                next,
                              );
                              if (enabled &&
                                  controller.isAccountUnlockedInSession(
                                    target.id,
                                  )) {
                                await controller.catchUpAutoMirrorsFor(
                                  target.id,
                                );
                              }
                            },
                          ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
        ],

        // Theme preference
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.appearanceTitle,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                SegmentedButton<ThemeMode>(
                  segments: [
                    ButtonSegment(
                      value: ThemeMode.system,
                      label: Text(l10n.themeAuto),
                      icon: const Icon(Icons.brightness_auto_outlined),
                    ),
                    ButtonSegment(
                      value: ThemeMode.light,
                      label: Text(l10n.themeLight),
                      icon: const Icon(Icons.light_mode_outlined),
                    ),
                    ButtonSegment(
                      value: ThemeMode.dark,
                      label: Text(l10n.themeDark),
                      icon: const Icon(Icons.dark_mode_outlined),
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
                  l10n.syncSettingsTitle,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.syncSettingsSubtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                SegmentedButton<VaultConflictStrategy>(
                  segments: [
                    ButtonSegment(
                      value: VaultConflictStrategy.pullAndMerge,
                      label: Text(l10n.syncAutoMerge),
                      icon: const Icon(Icons.merge_rounded),
                    ),
                    ButtonSegment(
                      value: VaultConflictStrategy.failOnConflict,
                      label: Text(l10n.syncStrict),
                      icon: const Icon(Icons.gpp_maybe_outlined),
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
                  title: Text(l10n.vaultIdTitle),
                  subtitle: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      config.vaultId,
                      style: const TextStyle(fontFamily: 'monospace'),
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.security_rounded),
                  title: Text(l10n.cryptographyTitle),
                  subtitle: Text(
                    'v${config.version} • Argon2id (${config.kdf.algorithm}) • XChaCha20-Poly1305',
                  ),
                ),
                const Divider(height: 1),
              ],
              ListTile(
                key: const Key('open_about_security_button'),
                leading: const Icon(Icons.info_outline_rounded),
                title: Text(l10n.aboutSecurityTitle),
                subtitle: Text(l10n.aboutSecuritySubtitle),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => AboutSecurityScreen(
                        onBeforeRestart: () async {
                          await controller.lockVault();
                          await controller.tempCache.wipeAll();
                        },
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        FilledButton.tonalIcon(
          onPressed: () => controller.lockVault(),
          icon: const Icon(Icons.lock_rounded),
          label: Text(l10n.lockVaultNow),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => controller.switchAccount(),
          icon: const Icon(Icons.swap_horiz_rounded),
          label: Text(l10n.switchAccountAction),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => controller.disconnectCloud(),
          icon: Icon(Icons.logout_rounded, color: scheme.error),
          label: Text(
            l10n.disconnectCloudAccount,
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
