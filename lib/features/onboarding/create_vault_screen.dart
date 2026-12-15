import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/vault_app_controller.dart';
import '../../core/crypto/crypto.dart';
import '../../l10n/app_localizations.dart';
import 'password_strength.dart';

/// Screen shown when no `vault.json` exists on the connected Drive.
class CreateVaultScreen extends StatefulWidget {
  const CreateVaultScreen({super.key, required this.controller});

  final VaultAppController controller;

  @override
  State<CreateVaultScreen> createState() => _CreateVaultScreenState();
}

class _CreateVaultScreenState extends State<CreateVaultScreen> {
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _recoveryConfirmed = false;
  bool _copiedRecovery = false;
  Timer? _clipboardClearTimer;
  Argon2Profile _profile = Argon2Profile.moderate;

  @override
  void dispose() {
    _clipboardClearTimer?.cancel();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pendingKey = widget.controller.pendingRecoveryKey;
    if (pendingKey != null) {
      return _buildRecoveryKeyStep(context, pendingKey);
    }
    return _buildCreatePasswordStep(context);
  }

  Widget _buildCreatePasswordStep(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final password = _passwordController.text;
    final confirm = _confirmController.text;
    final strength = PasswordStrengthResult.evaluate(password);
    final passwordsMatch = password.isNotEmpty && password == confirm;
    final canSubmit =
        !widget.controller.isBusy && password.length >= 8 && passwordsMatch;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.createVaultTitle),
        actions: [
          TextButton.icon(
            onPressed: widget.controller.isBusy
                ? null
                : () => widget.controller.disconnectCloud(),
            icon: const Icon(Icons.logout, size: 18),
            label: Text(l10n.changeCloud),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.vpn_key_rounded, size: 48, color: scheme.primary),
                  const SizedBox(height: 16),
                  Text(
                    l10n.noVaultDetectedTitle,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.noVaultDetectedSubtitle,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 24),

                  if (widget.controller.errorMessage != null) ...[
                    _ErrorBanner(message: widget.controller.errorMessage!),
                    const SizedBox(height: 16),
                  ],

                  TextField(
                    key: const Key('create_master_password_field'),
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: l10n.masterPasswordLabel,
                      prefixIcon: const Icon(Icons.lock_outline),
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
                  const SizedBox(height: 12),

                  _PasswordStrengthGauge(result: strength),
                  const SizedBox(height: 16),

                  TextField(
                    key: const Key('confirm_master_password_field'),
                    controller: _confirmController,
                    obscureText: _obscureConfirm,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: l10n.confirmMasterPasswordLabel,
                      prefixIcon: const Icon(Icons.lock_reset_outlined),
                      errorText: confirm.isNotEmpty && !passwordsMatch
                          ? l10n.passwordsDoNotMatch
                          : null,
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureConfirm
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                        onPressed: () =>
                            setState(() => _obscureConfirm = !_obscureConfirm),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  SegmentedButton<Argon2Profile>(
                    segments: [
                      ButtonSegment(
                        value: Argon2Profile.moderate,
                        label: Text(l10n.argon2Moderate),
                        icon: const Icon(Icons.shield_outlined),
                      ),
                      ButtonSegment(
                        value: Argon2Profile.interactive,
                        label: Text(l10n.argon2Fast),
                        icon: const Icon(Icons.bolt_outlined),
                      ),
                    ],
                    selected: {_profile},
                    onSelectionChanged: (selection) {
                      setState(() => _profile = selection.first);
                    },
                  ),
                  const SizedBox(height: 24),

                  FilledButton.icon(
                    key: const Key('create_vault_submit_button'),
                    onPressed: canSubmit
                        ? () => widget.controller.createVault(
                              password,
                              profile: _profile,
                            )
                        : null,
                    icon: widget.controller.isBusy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.shield_rounded),
                    label: Text(
                      widget.controller.isBusy
                          ? l10n.generatingArgon2Keys
                          : l10n.createEncryptedVault,
                    ),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRecoveryKeyStep(BuildContext context, String recoveryKey) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.recoveryKeyMandatoryTitle),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: scheme.tertiaryContainer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          color: scheme.onTertiaryContainer,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            l10n.recoveryKeyWarning,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onTertiaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            l10n.yourRecoveryKeyLabel,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: SelectableText(
                              recoveryKey,
                              key: const Key('recovery_key_text'),
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontFamily: 'monospace',
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.1,
                                height: 1.5,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          OutlinedButton.icon(
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(text: recoveryKey),
                              );
                              _clipboardClearTimer?.cancel();
                              _clipboardClearTimer = Timer(
                                const Duration(seconds: 60),
                                () {
                                  Clipboard.setData(
                                    const ClipboardData(text: ''),
                                  );
                                },
                              );
                              if (mounted) {
                                setState(() => _copiedRecovery = true);
                              }
                            },
                            icon: Icon(
                              _copiedRecovery
                                  ? Icons.check_rounded
                                  : Icons.copy_rounded,
                            ),
                            label: Text(
                              _copiedRecovery
                                  ? l10n.recoveryKeyCopied
                                  : l10n.copyRecoveryKey,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  CheckboxListTile(
                    key: const Key('recovery_saved_checkbox'),
                    value: _recoveryConfirmed,
                    onChanged: (value) =>
                        setState(() => _recoveryConfirmed = value ?? false),
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(l10n.recoverySavedCheckbox),
                  ),
                  const SizedBox(height: 20),

                  FilledButton.icon(
                    key: const Key('continue_after_recovery_button'),
                    onPressed: _recoveryConfirmed
                        ? widget.controller.confirmRecoveryKeySaved
                        : null,
                    icon: const Icon(Icons.arrow_forward_rounded),
                    label: Text(l10n.enterMyVault),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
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

class _PasswordStrengthGauge extends StatelessWidget {
  const _PasswordStrengthGauge({required this.result});

  final PasswordStrengthResult result;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (var i = 1; i <= 4; i++) ...[
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  height: 6,
                  decoration: BoxDecoration(
                    color: i <= result.score
                        ? result.color
                        : scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              if (i < 4) const SizedBox(width: 6),
            ],
          ],
        ),
        if (result.score > 0) ...[
          const SizedBox(height: 6),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Text(
                l10n.strengthPrefix(result.localizedLabel(l10n)),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: result.color,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                l10n.passwordMinHint,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              _CriteriaChip(label: l10n.criteriaMinLength, met: result.hasMinLength),
              _CriteriaChip(label: l10n.criteriaUpperLower, met: result.hasUpperAndLower),
              _CriteriaChip(label: l10n.criteriaDigits, met: result.hasDigits),
              _CriteriaChip(label: l10n.criteriaSymbols, met: result.hasSymbols),
            ],
          ),
        ],
      ],
    );
  }
}

class _CriteriaChip extends StatelessWidget {
  const _CriteriaChip({required this.label, required this.met});

  final String label;
  final bool met;

  @override
  Widget build(BuildContext context) {
    final color =
        met ? Colors.green : Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          met ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
          size: 14,
          color: color,
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color),
        ),
      ],
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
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
              message,
              style: TextStyle(color: scheme.onErrorContainer),
            ),
          ),
        ],
      ),
    );
  }
}
