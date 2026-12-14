import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/storage/storage.dart';
import '../../l10n/app_localizations.dart';

/// Step-by-step interactive guide inside ZKVdrive explaining how to create a
/// free public Google Desktop OAuth PKCE Client ID in ~2 minutes.
///
/// Optionally returns `({String clientId, String clientSecret})` via
/// `Navigator.pop(context, ...)`.
class GoogleSetupGuideScreen extends StatefulWidget {
  const GoogleSetupGuideScreen({
    super.key,
    this.initialClientId = '',
    this.initialClientSecret = '',
  });

  final String initialClientId;
  final String initialClientSecret;

  @override
  State<GoogleSetupGuideScreen> createState() => _GoogleSetupGuideScreenState();
}

class _GoogleSetupGuideScreenState extends State<GoogleSetupGuideScreen> {
  late final TextEditingController _clientIdCtrl;
  late final TextEditingController _clientSecretCtrl;
  bool _scopeCopied = false;

  @override
  void initState() {
    super.initState();
    _clientIdCtrl = TextEditingController(text: widget.initialClientId);
    _clientSecretCtrl = TextEditingController(text: widget.initialClientSecret);
  }

  @override
  void dispose() {
    _clientIdCtrl.dispose();
    _clientSecretCtrl.dispose();
    super.dispose();
  }

  Future<void> _openUrl(String url) async {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  Future<void> _copyScope() async {
    await Clipboard.setData(
      const ClipboardData(text: GoogleOAuthPkceClient.driveFileScope),
    );
    if (mounted) {
      setState(() => _scopeCopied = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final canSave = _clientIdCtrl.text.trim().isNotEmpty;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.googleGuideTitle)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  color: scheme.onPrimaryContainer,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n.googleGuideIntro,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Step 1
          _GuideStepCard(
            stepNumber: 1,
            title: l10n.googleGuideStep1Title,
            description: l10n.googleGuideStep1Body,
            actionLabel: l10n.googleGuideOpenCloudConsole,
            onAction: () =>
                _openUrl('https://console.cloud.google.com/projectcreate'),
          ),
          const SizedBox(height: 12),

          // Step 2
          _GuideStepCard(
            stepNumber: 2,
            title: l10n.googleGuideStep2Title,
            description: l10n.googleGuideStep2Body,
            actionLabel: l10n.googleGuideOpenDriveApi,
            onAction: () => _openUrl(
              'https://console.cloud.google.com/apis/library/drive.googleapis.com',
            ),
          ),
          const SizedBox(height: 12),

          // Step 3 (with 1-click Copy button for minimal drive.file scope)
          _GuideStepCard(
            stepNumber: 3,
            title: l10n.googleGuideStep3Title,
            description: l10n.googleGuideStep3Body,
            actionLabel: l10n.googleGuideOpenConsentScreen,
            onAction: () => _openUrl(
              'https://console.cloud.google.com/apis/credentials/consent',
            ),
            extra: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Directionality(
                            textDirection: TextDirection.ltr,
                            child: SelectableText(
                              GoogleOAuthPkceClient.driveFileScope,
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontFamily: 'monospace',
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: l10n.copyScopeTooltip,
                          onPressed: _copyScope,
                          icon: Icon(
                            _scopeCopied
                                ? Icons.check_rounded
                                : Icons.copy_rounded,
                            size: 18,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: scheme.tertiaryContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          size: 18,
                          color: scheme.onTertiaryContainer,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            l10n.googleGuideTestUsersWarning,
                            key: const Key('google_guide_test_users_warning'),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onTertiaryContainer,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Step 4
          _GuideStepCard(
            stepNumber: 4,
            title: l10n.googleGuideStep4Title,
            description: l10n.googleGuideStep4Body,
            actionLabel: l10n.googleGuideOpenCredentials,
            onAction: () => _openUrl(
              'https://console.cloud.google.com/apis/credentials',
            ),
          ),
          const SizedBox(height: 12),

          // Step 5: Direct paste & continue right inside the tutorial!
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 14,
                        backgroundColor: scheme.primary,
                        foregroundColor: scheme.onPrimary,
                        child: const Text(
                          '5',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          l10n.googleGuideStep5Title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.googleGuideStep5Body,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('google_guide_client_id_field'),
                    controller: _clientIdCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Google OAuth Client ID (PKCE)',
                      hintText: 'xxxx.apps.googleusercontent.com',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    key: const Key('google_guide_client_secret_field'),
                    controller: _clientSecretCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: l10n.googleClientSecretLabel,
                      hintText: 'GOCSPX-...',
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    key: const Key('google_guide_save_button'),
                    onPressed: canSave
                        ? () => Navigator.of(context).pop((
                              clientId: _clientIdCtrl.text.trim(),
                              clientSecret: _clientSecretCtrl.text.trim(),
                            ))
                        : null,
                    icon: const Icon(Icons.check_rounded),
                    label: Text(l10n.googleGuideSaveAndContinue),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GuideStepCard extends StatelessWidget {
  const _GuideStepCard({
    required this.stepNumber,
    required this.title,
    required this.description,
    required this.actionLabel,
    required this.onAction,
    this.extra,
  });

  final int stepNumber;
  final String title;
  final String description;
  final String actionLabel;
  final VoidCallback onAction;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: scheme.primaryContainer,
                  foregroundColor: scheme.onPrimaryContainer,
                  child: Text(
                    '$stepNumber',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              description,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            ?extra,
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.open_in_new_rounded, size: 16),
              label: Text(actionLabel),
            ),
          ],
        ),
      ),
    );
  }
}
