import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/languages.dart';

class LanguageState extends ChangeNotifier {
  static const _prefKey = 'display_language'; // stores Language.code

  Language _language = kLanguages.first;      // English default
  Language get language => _language;
  String get code => _language.code;

  /// True after a failed save so the UI can show a "not saved" hint
  /// (Requirement 10.7). Reset on the next successful save.
  bool _lastSaveFailed = false;
  bool get lastSaveFailed => _lastSaveFailed;

  /// Restore the persisted language, defaulting to English (10.5, 10.6).
  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefKey);
      _language = _byCodeOrEnglish(saved);
    } catch (_) {
      _language = kLanguages.first;           // unreadable → English
    }
    notifyListeners();
  }

  /// Set + persist the language; keep it in memory even if the write fails.
  Future<void> setLanguage(Language lang) async {
    _language = lang;
    _lastSaveFailed = false;
    notifyListeners();                         // picker closes, translating Text rebuilds
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, lang.code);
    } catch (_) {
      _lastSaveFailed = true;                  // kept in memory for session
      notifyListeners();
    }
  }

  static Language _byCodeOrEnglish(String? code) =>
      kLanguages.firstWhere((l) => l.code == code,
          orElse: () => kLanguages.first);
}

class LanguageScope extends InheritedNotifier<LanguageState> {
  const LanguageScope({
    super.key,
    required LanguageState notifier,
    required super.child,
  }) : super(notifier: notifier);

  static LanguageState of(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<LanguageScope>()!
      .notifier!;
}
