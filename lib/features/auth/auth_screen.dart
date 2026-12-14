import 'package:material_ui/material_ui.dart';

import '../../app/account_profile.dart';
import '../../app/locale_preferences.dart';
import '../../app/vault_app_controller.dart';
import '../../l10n/app_localizations.dart';
import '../settings/about_security_screen.dart';

/// Callback triggered when the user adds a new Google Drive account.
typedef GoogleDriveConnectHandler = Future<void> Function(
  BuildContext context,
  VaultAppController controller,
);

/// Callback triggered when the user opens an already-saved [AccountProfile].
typedef OpenAccountHandler = Future<void> Function(
  BuildContext context,
  VaultAppController controller,
  AccountProfile account,
);

/// Callback triggered when the user adds a new local encrypted folder vault.
typedef LocalFolderConnectHandler = Future<void> Function(
  BuildContext context,
  VaultAppController controller,
);

/// Callback triggered when the user adds a new WebDAV / Nextcloud vault.
typedef WebDavConnectHandler = Future<void> Function(
  BuildContext context,
  VaultAppController controller,
);

/// Home / Multi-Account Vault Switcher screen.
///
/// Features:
/// - Top bar right from startup with **Settings / Updates** (check latest release,
///   theme, security info) and **Language** switcher.
/// - Saved accounts list supporting multiple Google Drive accounts, WebDAV /
///   Nextcloud servers, and local encrypted folder vaults simultaneously.
class AuthScreen extends StatelessWidget {
  const AuthScreen({
    super.key,
    required this.controller,
    required this.onConnectGoogleDrive,
    this.onOpenAccount,
    this.onConnectLocalFolder,
    this.onConnectWebDav,
  });

  final VaultAppController controller;
  final GoogleDriveConnectHandler onConnectGoogleDrive;
  final OpenAccountHandler? onOpenAccount;
  final LocalFolderConnectHandler? onConnectLocalFolder;
  final WebDavConnectHandler? onConnectWebDav;

  void _openPreLoginSettings(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AboutSecurityScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final savedAccounts = controller.accounts;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Top bar available right from startup: Updates/About + Theme + Language
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  ActionChip(
                    key: const Key('auth_updates_settings_button'),
                    avatar: const Icon(Icons.system_update_alt_rounded, size: 18),
                    label: Text(l10n.aboutAndUpdatesChip),
                    onPressed: () => _openPreLoginSettings(context),
                  ),
                  const SizedBox(width: 8),
                  _OnboardingLanguagePicker(controller: controller),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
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
                        const SizedBox(height: 18),
                        Text(
                          l10n.appTitle,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l10n.authSubtitle,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 24),

                        if (controller.errorMessage != null) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: scheme.errorContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.error_outline,
                                  color: scheme.onErrorContainer,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    controller.errorMessage!,
                                    style: TextStyle(
                                      color: scheme.onErrorContainer,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],

                        // Saved accounts (multi-account support: 2+ Google Drives, Local Vaults, etc.)
                        if (savedAccounts.isNotEmpty) ...[
                          Text(
                            l10n.savedAccountsHeading,
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 10),
                          for (final account in savedAccounts) ...[
                            Card(
                              clipBehavior: Clip.antiAlias,
                              child: ListTile(
                                leading: Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: scheme.primaryContainer,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    switch (account.providerType) {
                                      AccountProviderType.googleDrive =>
                                        Icons.add_to_drive_rounded,
                                      AccountProviderType.webDav =>
                                        Icons.dns_rounded,
                                      AccountProviderType.localFolder =>
                                        Icons.folder_special_rounded,
                                    },
                                    color: scheme.onPrimaryContainer,
                                  ),
                                ),
                                title: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        account.label,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    if (controller.isAccountUnlockedInSession(
                                      account.id,
                                    )) ...[
                                      const SizedBox(width: 6),
                                      const Icon(
                                        Icons.lock_open_rounded,
                                        size: 16,
                                        color: Colors.green,
                                      ),
                                    ],
                                  ],
                                ),
                                subtitle: Text(
                                  switch (account.providerType) {
                                    AccountProviderType.googleDrive =>
                                      'Google Drive',
                                    AccountProviderType.webDav =>
                                      account.webDavUrl ?? 'WebDAV / Nextcloud',
                                    AccountProviderType.localFolder =>
                                      account.localFolderPath ??
                                          l10n.localVaultTitle,
                                  },
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                trailing: IconButton(
                                  tooltip: l10n.actionDelete,
                                  icon: const Icon(Icons.delete_outline_rounded),
                                  onPressed: controller.isBusy
                                      ? null
                                      : () =>
                                          controller.removeAccount(account.id),
                                ),
                                onTap: controller.isBusy || onOpenAccount == null
                                    ? null
                                    : () => onOpenAccount!(
                                          context,
                                          controller,
                                          account,
                                        ),
                              ),
                            ),
                            const SizedBox(height: 8),
                          ],
                          const SizedBox(height: 14),
                        ],

                        Text(
                          savedAccounts.isEmpty
                              ? l10n.chooseCloudStorage
                              : l10n.addAnotherAccountHeading,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Active: Google Drive (can add multiple accounts!)
                        _ProviderCard(
                          title: 'Google Drive',
                          subtitle: l10n.googleDriveSubtitle,
                          icon: Icons.add_to_drive_rounded,
                          enabled: !controller.isBusy,
                          badge: controller.isBusy ? null : l10n.activeBadge,
                          isLoading: controller.isBusy,
                          onTap: () => onConnectGoogleDrive(context, controller),
                        ),
                        const SizedBox(height: 10),

                        // Active: Local encrypted folder vault (zero setup!)
                        if (onConnectLocalFolder != null) ...[
                          _ProviderCard(
                            key: const Key('local_vault_provider_card'),
                            title: l10n.localVaultTitle,
                            subtitle: l10n.localVaultSubtitle,
                            icon: Icons.folder_special_rounded,
                            enabled: !controller.isBusy,
                            badge: l10n.activeBadge,
                            onTap: () =>
                                onConnectLocalFolder!(context, controller),
                          ),
                          const SizedBox(height: 10),
                        ],

                        _ProviderCard(
                          title: 'Microsoft OneDrive',
                          subtitle: l10n.oneDriveSubtitle,
                          icon: Icons.cloud_outlined,
                          enabled: false,
                          badge: l10n.comingSoonBadge,
                        ),
                        const SizedBox(height: 10),
                        _ProviderCard(
                          title: 'Dropbox',
                          subtitle: l10n.dropboxSubtitle,
                          icon: Icons.inventory_2_outlined,
                          enabled: false,
                          badge: l10n.comingSoonBadge,
                        ),
                        const SizedBox(height: 10),
                        _ProviderCard(
                          key: const Key('webdav_provider_card'),
                          title: 'WebDAV / Nextcloud',
                          subtitle: l10n.webDavSubtitle,
                          icon: Icons.dns_rounded,
                          enabled: onConnectWebDav != null && !controller.isBusy,
                          badge: onConnectWebDav != null
                              ? l10n.activeBadge
                              : l10n.comingSoonBadge,
                          onTap: onConnectWebDav == null
                              ? null
                              : () => onConnectWebDav!(context, controller),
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
          ],
        ),
      ),
    );
  }
}

class _OnboardingLanguagePicker extends StatelessWidget {
  const _OnboardingLanguagePicker({required this.controller});

  final VaultAppController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final currentCode = controller.locale?.languageCode;
    final currentLabel = currentCode == null
        ? l10n.systemDefaultLanguage
        : kSupportedLanguages
            .firstWhere(
              (lang) => lang.code == currentCode,
              orElse: () => kSupportedLanguages.first,
            )
            .nativeName;

    return PopupMenuButton<String>(
      key: const Key('onboarding_language_picker'),
      tooltip: l10n.languageLabel,
      onSelected: (value) {
        if (value == 'system') {
          controller.setLocale(null);
        } else {
          controller.setLocale(Locale(value));
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem<String>(
          value: 'system',
          child: Text(l10n.systemDefaultLanguage),
        ),
        const PopupMenuDivider(),
        for (final lang in kSupportedLanguages)
          PopupMenuItem<String>(
            value: lang.code,
            child: Text(lang.nativeName),
          ),
      ],
      child: Chip(
        avatar: const Icon(Icons.language_rounded, size: 18),
        label: Text(currentLabel),
      ),
    );
  }
}

class _ProviderCard extends StatelessWidget {
  const _ProviderCard({
    super.key,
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
