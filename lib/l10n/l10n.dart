import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../services/storage.dart';
import 'strings_a.dart' as a;
import 'strings_b.dart' as b;
import 'strings_c.dart' as c;
import 'strings_d.dart' as d;
import 'strings_en.dart';
import 'strings_e.dart';
import 'strings_en2.dart';

class AppLanguage {
  const AppLanguage(this.code, this.nativeName, this.englishName);
  final String code;
  final String nativeName;
  final String englishName;
}

/// Lightweight runtime localisation for the 15 supported languages.
class L10n extends ChangeNotifier {
  L10n._();
  static final L10n instance = L10n._();

  static const languages = [
    AppLanguage('en', 'English', 'English'),
    AppLanguage('hi', 'हिन्दी', 'Hindi'),
    AppLanguage('es', 'Español', 'Spanish'),
    AppLanguage('fr', 'Français', 'French'),
    AppLanguage('de', 'Deutsch', 'German'),
    AppLanguage('pt', 'Português', 'Portuguese'),
    AppLanguage('ru', 'Русский', 'Russian'),
    AppLanguage('it', 'Italiano', 'Italian'),
    AppLanguage('ja', '日本語', 'Japanese'),
    AppLanguage('ko', '한국어', 'Korean'),
    AppLanguage('zh', '简体中文', 'Chinese'),
    AppLanguage('ar', 'العربية', 'Arabic'),
    AppLanguage('tr', 'Türkçe', 'Turkish'),
    AppLanguage('id', 'Bahasa Indonesia', 'Indonesian'),
    AppLanguage('vi', 'Tiếng Việt', 'Vietnamese'),
  ];

  static const Map<String, Map<String, String>> _tables = {
    'en': en,
    'hi': a.hi,
    'es': a.es,
    'fr': a.fr,
    'de': a.de,
    'pt': a.pt,
    'ru': a.ru,
    'it': a.it,
    'ja': b.ja,
    'ko': b.ko,
    'zh': b.zh,
    'ar': b.ar,
    'tr': b.tr,
    'id': b.id,
    'vi': b.vi,
  };

  String _code = 'en';
  String get code => _code;
  Locale get locale => Locale(_code);
  AppLanguage get current => languages.firstWhere((l) => l.code == _code);
  List<Locale> get supportedLocales => [for (final l in languages) Locale(l.code)];

  /// Uses the saved choice, else the device language when supported.
  void load() {
    final saved = Storage.instance.language;
    final device = ui.PlatformDispatcher.instance.locale.languageCode;
    _code = saved ?? (_tables.containsKey(device) ? device : 'en');
  }

  void select(String code) {
    if (!_tables.containsKey(code) || code == _code) return;
    _code = code;
    Storage.instance.language = code;
    notifyListeners();
  }

  /// v1.2 feature strings, kept in separate tables.
  static const Map<String, Map<String, String>> _tables2 = {
    'en': en2,
    'hi': c.hi,
    'es': c.es,
    'fr': c.fr,
    'de': c.de,
    'pt': c.pt,
    'ru': c.ru,
    'it': c.it,
    'ja': d.ja,
    'ko': d.ko,
    'zh': d.zh,
    'ar': d.ar,
    'tr': d.tr,
    'id': d.id,
    'vi': d.vi,
  };

  static Map<String, String> extraTable(String code) => _tables2[code] ?? const {};

  String get(String key, [Map<String, Object>? args]) {
    var s = _tables[_code]?[key] ??
        _tables2[_code]?[key] ??
        objectiveStrings[_code]?[key] ??
        en[key] ??
        en2[key] ??
        objectiveStrings['en']![key] ??
        key;
    if (args != null) {
      args.forEach((k, v) => s = s.replaceAll('{$k}', '$v'));
    }
    return s;
  }
}

/// Shorthand: `tr('play')`, `tr('makeTile', {'tile': '2K'})`.
String tr(String key, [Map<String, Object>? args]) => L10n.instance.get(key, args);
