import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

/// Real-time password strength evaluation for the master password gauge.
class PasswordStrengthResult {
  const PasswordStrengthResult({
    required this.score,
    required this.color,
    required this.hasMinLength,
    required this.hasUpperAndLower,
    required this.hasDigits,
    required this.hasSymbols,
  });

  /// Score from 0 (empty) to 4 (excellent).
  final int score;
  final Color color;
  final bool hasMinLength;
  final bool hasUpperAndLower;
  final bool hasDigits;
  final bool hasSymbols;

  String localizedLabel(AppLocalizations l10n) => switch (score) {
        1 => l10n.strengthWeak,
        2 => l10n.strengthFair,
        3 => l10n.strengthGood,
        4 => l10n.strengthExcellent,
        _ => '',
      };

  static PasswordStrengthResult evaluate(String password) {
    if (password.isEmpty) {
      return const PasswordStrengthResult(
        score: 0,
        color: Colors.grey,
        hasMinLength: false,
        hasUpperAndLower: false,
        hasDigits: false,
        hasSymbols: false,
      );
    }

    final hasMinLength = password.length >= 12;
    final hasUpper = RegExp(r'[A-Z]').hasMatch(password);
    final hasLower = RegExp(r'[a-z]').hasMatch(password);
    final hasUpperAndLower = hasUpper && hasLower;
    final hasDigits = RegExp(r'[0-9]').hasMatch(password);
    final hasSymbols = RegExp(r'[^a-zA-Z0-9]').hasMatch(password);

    var points = 0;
    if (password.length >= 8) points++;
    if (hasMinLength) points++;
    if (hasUpperAndLower) points++;
    if (hasDigits) points++;
    if (hasSymbols) points++;
    if (password.length >= 16) points++;

    final int score;
    final Color color;

    if (points <= 2) {
      score = 1;
      color = Colors.red;
    } else if (points == 3) {
      score = 2;
      color = Colors.orange;
    } else if (points <= 4) {
      score = 3;
      color = Colors.lightGreen;
    } else {
      score = 4;
      color = Colors.green;
    }

    return PasswordStrengthResult(
      score: score,
      color: color,
      hasMinLength: hasMinLength,
      hasUpperAndLower: hasUpperAndLower,
      hasDigits: hasDigits,
      hasSymbols: hasSymbols,
    );
  }
}
