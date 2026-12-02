import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';

/// Persistent player progress and settings.
class Storage {
  Storage._(this._p);

  static late Storage instance;

  static Future<void> init() async {
    instance = Storage._(await SharedPreferences.getInstance());
  }

  final SharedPreferences _p;

  int get bestScore => _p.getInt('best') ?? 0;
  set bestScore(int v) => _p.setInt('best', v);

  int get coins => _p.getInt('coins') ?? 200;
  set coins(int v) => _p.setInt('coins', v);

  /// Highest level the player may start.
  int get unlockedLevel => _p.getInt('unlocked') ?? 1;
  set unlockedLevel(int v) => _p.setInt('unlocked', v);

  int get totalMerges => _p.getInt('merges') ?? 0;
  set totalMerges(int v) => _p.setInt('merges', v);

  int get gamesPlayed => _p.getInt('games') ?? 0;
  set gamesPlayed(int v) => _p.setInt('games', v);

  int get highestTileExp => _p.getInt('maxTile') ?? 0;
  set highestTileExp(int v) => _p.setInt('maxTile', v);

  int starsFor(int level) => _p.getInt('stars_$level') ?? 0;
  void setStars(int level, int stars) {
    if (stars > starsFor(level)) _p.setInt('stars_$level', stars);
  }

  int get totalStars {
    var s = 0;
    for (var l = 1; l <= unlockedLevel; l++) {
      s += starsFor(l);
    }
    return s;
  }

  // ------------------------------------------------------------ boosters --

  int get undoCount => _p.getInt('undoCount') ?? AppConfig.startingBoosters;
  set undoCount(int v) => _p.setInt('undoCount', v);

  int get smashCount => _p.getInt('smashCount') ?? AppConfig.startingBoosters;
  set smashCount(int v) => _p.setInt('smashCount', v);

  // --------------------------------------------------------------- daily --

  static String dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Set<String> get dailyDone => (_p.getStringList('dailyDone') ?? const []).toSet();
  bool isDailyDone(DateTime d) => dailyDone.contains(dayKey(d));
  void markDailyDone(DateTime d) =>
      _p.setStringList('dailyDone', (dailyDone..add(dayKey(d))).toList());

  // ------------------------------------------------------------ settings --

  bool get music => _p.getBool('music') ?? true;
  set music(bool v) => _p.setBool('music', v);

  bool get sound => _p.getBool('sound') ?? true;
  set sound(bool v) => _p.setBool('sound', v);

  bool get haptics => _p.getBool('haptics') ?? true;
  set haptics(bool v) => _p.setBool('haptics', v);

  bool get seenTutorial => _p.getBool('tutorial') ?? false;
  set seenTutorial(bool v) => _p.setBool('tutorial', v);

  String? get language => _p.getString('lang');
  set language(String? v) => v == null ? _p.remove('lang') : _p.setString('lang', v);

  /// Cached subscription state; refreshed from Google Play on launch.
  bool get adFree => _p.getBool('adFree') ?? false;
  set adFree(bool v) => _p.setBool('adFree', v);

  Map<String, dynamic>? get savedGame {
    final s = _p.getString('save');
    if (s == null) return null;
    try {
      return Map<String, dynamic>.from(jsonDecode(s) as Map);
    } catch (_) {
      return null;
    }
  }

  set savedGame(Map<String, dynamic>? v) =>
      v == null ? _p.remove('save') : _p.setString('save', jsonEncode(v));
}
