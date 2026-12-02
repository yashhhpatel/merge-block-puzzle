import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../services/storage.dart';
import 'strings_a.dart' as a;
import 'strings_b.dart' as b;
import 'strings_en.dart';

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

  String get(String key, [Map<String, Object>? args]) {
    var s = _tables[_code]?[key] ?? en[key] ?? key;
    if (args != null) {
      args.forEach((k, v) => s = s.replaceAll('{$k}', '$v'));
    }
    return s;
  }
}

/// Shorthand: `tr('play')`, `tr('makeTile', {'tile': '2K'})`.
String tr(String key, [Map<String, Object>? args]) => L10n.instance.get(key, args);
