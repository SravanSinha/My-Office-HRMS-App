import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_office_hrms/core/l10n/app_strings.dart';

/// Keeps the language files complete: every text the app asks to translate
/// must be in every language file, with the same {0} placeholders.
void main() {
  final languages = AppLanguage.all.where((l) => l.code != 'en').toList();
  final placeholder = RegExp(r'\{\d+\}');
  Set<String> slots(String s) => placeholder.allMatches(s).map((m) => m.group(0)!).toSet();

  String unescape(String s) => s.replaceAllMapped(RegExp(r'\\(.)'), (m) => m.group(1) == 'n' ? '\n' : m.group(1)!);

  Set<String> textsInCode() {
    final single = RegExp(r"(?<![\w.])tr\(\s*'((?:[^'\\\n]|\\.)*)'\s*[,)]");
    final double = RegExp(r'(?<![\w.])tr\(\s*"((?:[^"\\\n]|\\.)*)"\s*[,)]');
    final out = <String>{};
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart') || f.path.contains('${Platform.pathSeparator}l10n${Platform.pathSeparator}')) continue;
      final src = f.readAsStringSync();
      for (final m in [...single.allMatches(src), ...double.allMatches(src)]) {
        final t = unescape(m.group(1)!);
        if (!t.contains(r'$')) out.add(t);
      }
    }
    return out;
  }

  test('every text in the code has a translation in every language', () {
    final texts = textsInCode();
    expect(texts.length, greaterThan(500));
    for (final l in languages) {
      final missing = texts.where((t) => !l.strings.containsKey(t)).toList()..sort();
      expect(missing, isEmpty, reason: '${l.name} is missing ${missing.length} texts');
    }
  });

  test('every language has the same keys', () {
    final first = languages.first.strings.keys.toSet();
    for (final l in languages.skip(1)) {
      expect(l.strings.keys.toSet().difference(first), isEmpty, reason: '${l.name} has extra keys');
      expect(first.difference(l.strings.keys.toSet()), isEmpty, reason: '${l.name} is missing keys');
    }
  });

  test('translations keep the same placeholders', () {
    for (final l in languages) {
      final bad = [
        for (final e in l.strings.entries)
          if (!setEquals(slots(e.key), slots(e.value))) e.key,
      ];
      expect(bad, isEmpty, reason: '${l.name}: placeholders differ');
    }
  });

  test('tr fills placeholders in any order', () {
    expect(tr('{0} of {1}', [2, 5]), '2 of 5');
  });
}

bool setEquals(Set<String> a, Set<String> b) => a.length == b.length && a.containsAll(b);
