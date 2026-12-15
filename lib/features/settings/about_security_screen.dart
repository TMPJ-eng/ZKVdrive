import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/update_checker_service.dart';
import '../../l10n/app_localizations.dart';

/// "About & Security" screen explaining ZKVdrive's 100% zero-knowledge design,
/// GNU GPLv3 license, current local app version, 100% manual update check, and
/// direct link to the GitHub repository.
class AboutSecurityScreen extends StatefulWidget {
  const AboutSecurityScreen({
    super.key,
    this.updateChecker,
    this.currentVersionOverride,
    this.openInstallerOverride,
    this.onBeforeRestart,
  });

  final UpdateCheckerService? updateChecker;
  final String? currentVersionOverride;
  final Future<bool> Function(File file)? openInstallerOverride;
  final Future<void> Function()? onBeforeRestart;

  static final Uri githubRepoUri =
      Uri.parse('https://github.com/TMPJ-eng/ZKVdrive');

  @override
  State<AboutSecurityScreen> createState() => _AboutSecurityScreenState();
}

class _AboutSecurityScreenState extends State<AboutSecurityScreen> {
  late final UpdateCheckerService _checker;
  String? _localVersion;
  bool _checkingUpdate = false;
  UpdateCheckResult? _updateResult;
  String? _updateError;

  bool _downloadingUpdate = false;
  bool _preparingInstall = false;
  UpdateDownloadProgress? _downloadProgress;
  DownloadedUpdateResult? _downloadedUpdate;
  StagedMacOsUpdate? _stagedMacOsUpdate;
  String? _downloadError;

  @override
  void initState() {
    super.initState();
    _checker = widget.updateChecker ?? UpdateCheckerService();
    if (widget.currentVersionOverride != null) {
      _localVersion = widget.currentVersionOverride;
    } else {
      _loadLocalVersion();
    }
  }

  Future<void> _loadLocalVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (mounted) {
        setState(() => _localVersion = info.version);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _localVersion = '0.1.0');
      }
    }
  }

  Future<void> _checkForUpdates() async {
    if (_checkingUpdate || _downloadingUpdate) return;
    setState(() {
      _checkingUpdate = true;
      _updateError = null;
      _updateResult = null;
      _downloadedUpdate = null;
      _stagedMacOsUpdate = null;
      _downloadProgress = null;
      _downloadError = null;
    });

    try {
      final result = await _checker.checkForUpdates(
        currentVersion: _localVersion ?? '0.1.0',
      );
      if (!mounted) return;
      setState(() => _updateResult = result);
    } catch (e) {
      if (!mounted) return;
      setState(() => _updateError = e.toString());
    } finally {
      if (mounted) {
        setState(() => _checkingUpdate = false);
      }
    }
  }

  Future<void> _downloadAndInstallUpdate(UpdateCheckResult update) async {
    if (_downloadingUpdate) return;
    setState(() {
      _downloadingUpdate = true;
      _preparingInstall = false;
      _downloadError = null;
      _downloadedUpdate = null;
      _stagedMacOsUpdate = null;
      _downloadProgress = const UpdateDownloadProgress(
        phase: UpdateDownloadPhase.downloading,
        receivedBytes: 0,
      );
    });

    try {
      final downloaded = await _checker.downloadAndVerifyUpdate(
        update: update,
        onProgress: (progress) {
          if (mounted) {
            setState(() => _downloadProgress = progress);
          }
        },
      );
      if (!mounted) return;

      StagedDesktopUpdate? staged;
      if (widget.openInstallerOverride == null &&
          (Platform.isMacOS || Platform.isWindows || Platform.isLinux)) {
        setState(() => _preparingInstall = true);
        staged = await _checker.stageDesktopUpdate(downloaded.file);
      }
      if (!mounted) return;

      setState(() {
        _preparingInstall = false;
        _downloadedUpdate = downloaded;
        _stagedMacOsUpdate = staged;
      });

      if (staged == null) {
        await _openInstallerFile(downloaded.file);
      }
    } catch (e) {
      if (!mounted) return;
      final message = e is UpdateCheckException ? e.message : e.toString();
      setState(() => _downloadError = message);
    } finally {
      if (mounted) {
        setState(() {
          _downloadingUpdate = false;
          _preparingInstall = false;
        });
      }
    }
  }

  Future<bool> _openInstallerFile(File file) async {
    final override = widget.openInstallerOverride;
    if (override != null) {
      return override(file);
    }

    final launched = await launchUrl(
      Uri.file(file.path),
      mode: LaunchMode.externalApplication,
    );
    if (launched) return true;

    try {
      if (Platform.isMacOS) {
        final result = await Process.run('open', [file.path]);
        return result.exitCode == 0;
      }
      if (Platform.isLinux) {
        final result = await Process.run('xdg-open', [file.path]);
        return result.exitCode == 0;
      }
    } catch (_) {
      // Fall through and let the user open manually via GitHub if needed.
    }
    return false;
  }

  Future<void> _openUri(BuildContext context, Uri uri) async {
    final l10n = AppLocalizations.of(context);
    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched && context.mounted) {
      await Clipboard.setData(ClipboardData(text: uri.toString()));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.aboutGithubCopied)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final versionText = _localVersion ?? '…';

    return Scaffold(
      appBar: AppBar(title: Text(l10n.aboutSecurityTitle)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(
                Icons.verified_user_rounded,
                size: 34,
                color: scheme.onPrimaryContainer,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            l10n.appTitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.aboutTagline,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            l10n.currentVersionLabel(versionText),
            key: const Key('about_current_version_text'),
            textAlign: TextAlign.center,
            style: theme.textTheme.labelMedium?.copyWith(
              color: scheme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 20),

          // Manual opt-in update checker card (zero unsolicited traffic)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.system_update_alt_rounded, color: scheme.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          l10n.updatesSectionTitle,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.updatesManualOnlyNote,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 14),

                  FilledButton.tonalIcon(
                    key: const Key('about_check_updates_button'),
                    onPressed: _checkingUpdate ? null : _checkForUpdates,
                    icon: _checkingUpdate
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh_rounded),
                    label: Text(
                      _checkingUpdate
                          ? l10n.checkingForUpdates
                          : l10n.checkForUpdatesButton,
                    ),
                  ),

                  if (_updateError != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      l10n.updateCheckError,
                      style: TextStyle(color: scheme.error),
                    ),
                  ],

                  if (_updateResult != null) ...[
                    const SizedBox(height: 12),
                    if (_updateResult!.hasUpdate) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              l10n.updateAvailableMessage(
                                _updateResult!.latestVersion,
                              ),
                              key: const Key('about_update_available_text'),
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: scheme.onPrimaryContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 10),
                            if (_downloadingUpdate &&
                                _downloadProgress != null) ...[
                              LinearProgressIndicator(
                                value: _preparingInstall ||
                                        _downloadProgress!.phase ==
                                            UpdateDownloadPhase.verifying
                                    ? null
                                    : _downloadProgress!.fraction,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _preparingInstall
                                    ? l10n.preparingUpdateInstall
                                    : _downloadProgress!.phase ==
                                            UpdateDownloadPhase.verifying
                                        ? l10n.verifyingUpdateChecksum
                                        : l10n.downloadingUpdateProgress(
                                            ((_downloadProgress!.fraction ??
                                                        0) *
                                                    100)
                                                .round(),
                                          ),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onPrimaryContainer,
                                ),
                              ),
                            ] else if (_stagedMacOsUpdate != null) ...[
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(
                                    Icons.verified_rounded,
                                    color: Colors.green,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      l10n.updateReadyToRestart(
                                        _updateResult!.latestVersion,
                                      ),
                                      key: const Key(
                                        'about_update_ready_restart_text',
                                      ),
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        color: scheme.onPrimaryContainer,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              FilledButton.icon(
                                key: const Key('about_restart_update_button'),
                                onPressed: () async {
                                  try {
                                    await widget.onBeforeRestart?.call();
                                  } catch (_) {}
                                  await _checker
                                      .applyStagedDesktopUpdateAndRestart(
                                    _stagedMacOsUpdate!,
                                  );
                                },
                                icon: const Icon(Icons.restart_alt_rounded),
                                label: Text(l10n.restartToUpdateButton),
                              ),
                            ] else if (_downloadedUpdate != null) ...[
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(
                                    Icons.verified_rounded,
                                    color: Colors.green,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      l10n.updateReadyInstalled,
                                      key: const Key(
                                        'about_update_installed_text',
                                      ),
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        color: scheme.onPrimaryContainer,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              FilledButton.icon(
                                key: const Key('about_reopen_installer_button'),
                                onPressed: () => _openInstallerFile(
                                  _downloadedUpdate!.file,
                                ),
                                icon: const Icon(Icons.launch_rounded),
                                label: Text(l10n.updateOpenInstallerAgain),
                              ),
                            ] else ...[
                              if (_checker.supportsInAppDownload &&
                                  _updateResult!.downloadUrl != null) ...[
                                FilledButton.icon(
                                  key: const Key(
                                    'about_download_update_button',
                                  ),
                                  onPressed: () =>
                                      _downloadAndInstallUpdate(_updateResult!),
                                  icon: const Icon(Icons.download_rounded),
                                  label: Text(l10n.downloadAndInstallButton),
                                ),
                                const SizedBox(height: 6),
                                TextButton.icon(
                                  onPressed: () => _openUri(
                                    context,
                                    _updateResult!.releaseUrl,
                                  ),
                                  icon: const Icon(
                                    Icons.open_in_new_rounded,
                                    size: 16,
                                  ),
                                  label: Text(l10n.openOnGithubButton),
                                ),
                              ] else
                                FilledButton.icon(
                                  key: const Key(
                                    'about_download_update_button',
                                  ),
                                  onPressed: () => _openUri(
                                    context,
                                    _updateResult!.targetUri,
                                  ),
                                  icon: const Icon(Icons.download_rounded),
                                  label: Text(l10n.downloadUpdateButton),
                                ),
                            ],
                            if (_downloadError != null) ...[
                              const SizedBox(height: 8),
                              Text(
                                l10n.updateDownloadFailed(_downloadError!),
                                key: const Key('about_download_error_text'),
                                style: TextStyle(color: scheme.error),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ] else ...[
                      Row(
                        children: [
                          const Icon(
                            Icons.check_circle_rounded,
                            color: Colors.green,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              l10n.appUpToDateMessage(versionText),
                              key: const Key('about_up_to_date_text'),
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          _InfoSectionCard(
            icon: Icons.enhanced_encryption_rounded,
            title: l10n.aboutZkHeading,
            bullets: [
              l10n.aboutZkBullet1,
              l10n.aboutZkBullet2,
              l10n.aboutZkBullet3,
              l10n.aboutZkBullet4,
              l10n.aboutZkBullet5,
            ],
          ),
          const SizedBox(height: 12),

          _InfoSectionCard(
            icon: Icons.gavel_rounded,
            title: l10n.aboutLicenseHeading,
            bullets: [
              l10n.aboutLicenseBullet1,
              l10n.aboutLicenseBullet2,
            ],
          ),
          const SizedBox(height: 12),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.code_rounded, color: scheme.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          l10n.aboutGithubHeading,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: SelectableText(
                      'https://github.com/TMPJ-eng/ZKVdrive',
                      key: const Key('about_github_url_text'),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontFamily: 'monospace',
                        color: scheme.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    key: const Key('about_open_github_button'),
                    onPressed: () =>
                        _openUri(context, AboutSecurityScreen.githubRepoUri),
                    icon: const Icon(Icons.open_in_new_rounded),
                    label: Text(l10n.aboutOpenGithub),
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

class _InfoSectionCard extends StatelessWidget {
  const _InfoSectionCard({
    required this.icon,
    required this.title,
    required this.bullets,
  });

  final IconData icon;
  final String title;
  final List<String> bullets;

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
                Icon(icon, color: scheme.primary),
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
            const SizedBox(height: 12),
            for (final bullet in bullets) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('• ', style: TextStyle(color: scheme.primary)),
                  Expanded(
                    child: Text(
                      bullet,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
            ],
          ],
        ),
      ),
    );
  }
}
