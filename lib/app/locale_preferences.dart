import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Metadata for a language supported by ZKVdrive.
class SupportedLanguage {
  const SupportedLanguage({
    required this.code,
    required this.nativeName,
  });

  final String code;
  final String nativeName;

  Locale get locale => Locale(code);
}

/// Ordered list of the 8 supported application languages (`en` is default).
const List<SupportedLanguage> kSupportedLanguages = [
  SupportedLanguage(code: 'en', nativeName: 'English'),
  SupportedLanguage(code: 'fr', nativeName: 'Français'),
  SupportedLanguage(code: 'ar', nativeName: 'العربية'),
  SupportedLanguage(code: 'es', nativeName: 'Español'),
  SupportedLanguage(code: 'zh', nativeName: '简体中文'),
  SupportedLanguage(code: 'pt', nativeName: 'Português'),
  SupportedLanguage(code: 'de', nativeName: 'Deutsch'),
  SupportedLanguage(code: 'hi', nativeName: 'हिन्दी'),
];

/// Abstraction over local language preference storage for clean unit testing.
abstract interface class LocalePreferenceStore {
  Future<String?> readLanguageCode();
  Future<void> writeLanguageCode(String? code);
}

/// Persists the user's selected locale locally via `shared_preferences`.
class SharedPreferencesLocaleStore implements LocalePreferenceStore {
  static const String _prefKey = 'zkvdrive_locale_code';

  @override
  Future<String?> readLanguageCode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_prefKey);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> writeLanguageCode(String? code) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (code == null || code.isEmpty) {
        await prefs.remove(_prefKey);
      } else {
        await prefs.setString(_prefKey, code);
      }
    } catch (_) {}
  }
}

/// In-memory [LocalePreferenceStore] for tests.
class InMemoryLocalePreferenceStore implements LocalePreferenceStore {
  String? _code;

  @override
  Future<String?> readLanguageCode() async => _code;

  @override
  Future<void> writeLanguageCode(String? code) async {
    _code = code;
  }
}
