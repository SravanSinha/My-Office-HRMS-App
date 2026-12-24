import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'hi.dart';
import 'mr.dart';

/// Languages offered in Settings.
class AppLanguage {
  const AppLanguage(this.code, this.name, this.nativeName, this.strings);
  final String code;
  final String name;
  final String nativeName;

  /// English text -> text in this language. Empty for English.
  final Map<String, String> strings;

  /// To add a language: make a file like hi.dart and add one line here.
  static const all = [
    AppLanguage('en', 'English', 'English', {}),
    AppLanguage('hi', 'Hindi', 'हिन्दी', hindi),
    AppLanguage('mr', 'Marathi', 'मराठी', marathi),
  ];
}

/// Holds the chosen language and saves it on the device.
class LanguageManager extends ChangeNotifier {
  LanguageManager._();
  static final LanguageManager instance = LanguageManager._();

  static const _key = 'app_language';
  String _code = 'en';

  String get code => _code;
  Locale get locale => Locale(_code);
  AppLanguage get current => AppLanguage.all.firstWhere((l) => l.code == _code, orElse: () => AppLanguage.all.first);

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final c = prefs.getString(_key);
      if (c != null && AppLanguage.all.any((l) => l.code == c)) _code = c;
    } catch (_) {}
  }

  Future<void> select(String code) async {
    if (code == _code) return;
    _code = code;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, code);
    } catch (_) {}
  }
}

/// Translates an English UI string into the chosen language.
///
/// The English text is the key, so a missing translation shows English.
/// Translations live in one file per language (hi.dart, mr.dart).
///
/// Texts with numbers or names use placeholders: `tr('{0} days left', [n])`.
/// The translation keeps {0} where the value goes, in any position.
String tr(String en, [List<Object?> args = const []]) {
  final lang = LanguageManager.instance.current;
  var s = lang.strings[en] ?? en;
  for (var i = 0; i < args.length; i++) {
    s = s.replaceAll('{$i}', '${args[i] ?? ''}');
  }
  return s;
}

/// True when [en] has a translation in every language.
bool hasTranslation(String en) => AppLanguage.all.every((l) => l.code == 'en' || l.strings.containsKey(en));
