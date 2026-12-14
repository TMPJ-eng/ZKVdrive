import 'package:material_ui/material_ui.dart';

import '../../app/account_profile.dart';
import '../../app/vault_app_controller.dart';
import '../../l10n/app_localizations.dart';

/// Screen shown when `vault.json` already exists on the connected Drive.
class UnlockVaultScreen extends StatefulWidget {
  const UnlockVaultScreen({super.key, required this.controller});

  final VaultAppController controller;

  @override
  State<UnlockVaultScreen> createState() => _UnlockVaultScreenState();
}

class _UnlockVaultScreenState extends State<UnlockVaultScreen> {
  final _inputController = TextEditingController();
  bool _obscurePassword = true;
  bool _useRecoveryKey = false;

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final value = _inputController.text.trim();
    if (value.isEmpty || widget.controller.isBusy) return;
    if (_useRecoveryKey) {
      await widget.controller.unlockWithRecoveryKey(value);
    } else {
      await widget.controller.unlockWithPassword(_inputController.text);
    }
  }

  String? _resolveError(AppLocalizations l10n) {
    final code = widget.controller.errorCode;
    if (code != null) {
      return switch (code) {
        VaultUiErrorCode.invalidPassword => l10n.invalidPasswordError,
        VaultUiErrorCode.invalidRecoveryKey => l10n.invalidRecoveryKeyError,
        VaultUiErrorCode.biometricCancelled => l10n.biometricCancelledError,
      };
    }
    return widget.controller.errorMessage;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final errorText = _resolveError(l10n);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.unlockTitle),
        actions: [
          TextButton.icon(
            onPressed: widget.controller.isBusy
                ? null
                : () => widget.controller.disconnectCloud(),
            icon: const Icon(Icons.logout, size: 18),
            label: Text(l10n.disconnect),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Icon(
                        _useRecoveryKey
                            ? Icons.key_rounded
                            : Icons.lock_rounded,
                        size: 34,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    _useRecoveryKey
                        ? l10n.vaultRecoveryTitle
                        : l10n.vaultLockedTitle,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _useRecoveryKey
                        ? l10n.unlockRecoverySubtitle
                        : l10n.unlockPasswordSubtitle,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 24),

                  if (errorText != null) ...[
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
                              errorText,
                              style: TextStyle(color: scheme.onErrorContainer),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  TextField(
                    key: const Key('unlock_secret_field'),
                    controller: _inputController,
                    obscureText: !_useRecoveryKey && _obscurePassword,
                    maxLines: _useRecoveryKey ? 2 : 1,
                    onSubmitted: (_) => _submit(),
                    style: _useRecoveryKey
                        ? const TextStyle(fontFamily: 'monospace')
                        : null,
                    decoration: InputDecoration(
                      labelText: _useRecoveryKey
                          ? l10n.recoveryKeyInputLabel
                          : l10n.masterPasswordLabel,
                      prefixIcon: Icon(
                        _useRecoveryKey
                            ? Icons.vpn_key_outlined
                            : Icons.lock_outline,
                      ),
                      suffixIcon: _useRecoveryKey
                          ? null
                          : IconButton(
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                              onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  CheckboxListTile(
                    key: const Key('unlock_chill_mode_checkbox'),
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: widget.controller.securityMode ==
                        VaultSecurityMode.chill,
                    onChanged: (val) => widget.controller.setSecurityMode(
                      val == true
                          ? VaultSecurityMode.chill
                          : VaultSecurityMode.ultraSecure,
                    ),
                    title: Text(
                      l10n.rememberOnThisDeviceLabel,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  FilledButton.icon(
                    key: const Key('unlock_submit_button'),
                    onPressed: widget.controller.isBusy ? null : _submit,
                    icon: widget.controller.isBusy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.lock_open_rounded),
                    label: Text(
                      widget.controller.isBusy
                          ? l10n.decryptingLocally
                          : l10n.unlockButton,
                    ),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),

                  if (widget.controller.biometricEnabled &&
                      !_useRecoveryKey) ...[
                    const SizedBox(height: 12),
                    FilledButton.tonalIcon(
                      key: const Key('biometric_unlock_button'),
                      onPressed: widget.controller.isBusy
                          ? null
                          : () => widget.controller.unlockWithBiometrics(),
                      icon: const Icon(Icons.fingerprint_rounded),
                      label: Text(l10n.unlockWithBiometrics),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ],

                  const SizedBox(height: 12),

                  TextButton(
                    key: const Key('toggle_recovery_mode_button'),
                    onPressed: widget.controller.isBusy
                        ? null
                        : () {
                            widget.controller.clearError();
                            _inputController.clear();
                            setState(() => _useRecoveryKey = !_useRecoveryKey);
                          },
                    child: Text(
                      _useRecoveryKey
                          ? l10n.useMasterPassword
                          : l10n.forgotPasswordUseRecovery,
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
