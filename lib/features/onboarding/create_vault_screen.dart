import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../app/vault_app_controller.dart';
import '../../core/crypto/crypto.dart';
import 'password_strength.dart';

/// Screen shown when no `vault.json` exists on the connected Drive.
///
/// Step 1: Choose a strong master password (with live strength gauge).
/// Step 2: Mandatory display & confirmation of the 256-bit recovery key.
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
  Argon2Profile _profile = Argon2Profile.moderate;

  @override
  void dispose() {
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
    final password = _passwordController.text;
    final confirm = _confirmController.text;
    final strength = PasswordStrengthResult.evaluate(password);
    final passwordsMatch = password.isNotEmpty && password == confirm;
    final canSubmit =
        !widget.controller.isBusy && password.length >= 8 && passwordsMatch;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Créer votre coffre'),
        actions: [
          TextButton.icon(
            onPressed: widget.controller.isBusy
                ? null
                : () => widget.controller.disconnectCloud(),
            icon: const Icon(Icons.logout, size: 18),
            label: const Text('Changer de cloud'),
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
                  Icon(
                    Icons.vpn_key_rounded,
                    size: 48,
                    color: scheme.primary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Aucun coffre détecté sur ce Drive',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Choisissez un mot de passe maître robuste. Il dérive '
                    'localement votre clé Argon2id et ne quitte jamais votre appareil.',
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
                      labelText: 'Mot de passe maître',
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

                  // Password strength gauge
                  _PasswordStrengthGauge(result: strength),
                  const SizedBox(height: 16),

                  TextField(
                    key: const Key('confirm_master_password_field'),
                    controller: _confirmController,
                    obscureText: _obscureConfirm,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: 'Confirmer le mot de passe maître',
                      prefixIcon: const Icon(Icons.lock_reset_outlined),
                      errorText: confirm.isNotEmpty && !passwordsMatch
                          ? 'Les mots de passe ne correspondent pas'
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

                  // Argon2id profile selector
                  SegmentedButton<Argon2Profile>(
                    segments: const [
                      ButtonSegment(
                        value: Argon2Profile.moderate,
                        label: Text('Modéré'),
                        icon: Icon(Icons.shield_outlined),
                      ),
                      ButtonSegment(
                        value: Argon2Profile.interactive,
                        label: Text('Rapide'),
                        icon: Icon(Icons.bolt_outlined),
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
                          ? 'Génération des clés Argon2id...'
                          : 'Créer le coffre chiffré',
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Clé de récupération obligatoire'),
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
                            'ZKVdrive ne peut pas réinitialiser votre mot de passe. '
                            'Conservez cette clé de récupération hors ligne (papier ou '
                            'gestionnaire de mots de passe) : elle ne sera affichée qu\'une seule fois.',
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
                            'Votre clé de récupération (256 bits)',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 12),
                          SelectableText(
                            recoveryKey,
                            key: const Key('recovery_key_text'),
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.1,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 16),
                          OutlinedButton.icon(
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(text: recoveryKey),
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
                                  ? 'Clé copiée dans le presse-papiers'
                                  : 'Copier la clé de récupération',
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
                    title: const Text(
                      'J\'ai sauvegardé ma clé de récupération en lieu sûr et '
                      'je comprends qu\'elle est indispensable en cas d\'oubli.',
                    ),
                  ),
                  const SizedBox(height: 20),

                  FilledButton.icon(
                    key: const Key('continue_after_recovery_button'),
                    onPressed: _recoveryConfirmed
                        ? widget.controller.confirmRecoveryKeySaved
                        : null,
                    icon: const Icon(Icons.arrow_forward_rounded),
                    label: const Text('Accéder à mon coffre'),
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
                'Robustesse : ${result.label}',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: result.color,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                'Min. 8 car. (12+ recommandé)',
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
              _CriteriaChip(label: '12+ car.', met: result.hasMinLength),
              _CriteriaChip(label: 'Maj/min', met: result.hasUpperAndLower),
              _CriteriaChip(label: 'Chiffres', met: result.hasDigits),
              _CriteriaChip(label: 'Symboles', met: result.hasSymbols),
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
    final color = met ? Colors.green : Theme.of(context).colorScheme.onSurfaceVariant;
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
