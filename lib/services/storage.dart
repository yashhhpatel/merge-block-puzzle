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

  int get swapCount => _p.getInt('swapCount') ?? AppConfig.startingBoosters;
  set swapCount(int v) => _p.setInt('swapCount', v);

  int get freezeCount => _p.getInt('freezeCount') ?? AppConfig.startingBoosters;
  set freezeCount(int v) => _p.setInt('freezeCount', v);

  // --------------------------------------------------------------- daily --

  static String dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Set<String> get dailyDone => (_p.getStringList('dailyDone') ?? const []).toSet();
  bool isDailyDone(DateTime d) => dailyDone.contains(dayKey(d));
  void markDailyDone(DateTime d) =>
      _p.setStringList('dailyDone', (dailyDone..add(dayKey(d))).toList());

  /// Consecutive real days on which that day's challenge was completed.
  int get streak {
    final last = _p.getString('streakLast');
    if (last == null) return 0;
    final today = dayKey(DateTime.now());
    final yesterday = dayKey(DateTime.now().subtract(const Duration(days: 1)));
    return (last == today || last == yesterday) ? _p.getInt('streak') ?? 0 : 0;
  }

  int get bestStreak => _p.getInt('bestStreak') ?? 0;

  /// Call when *today's* challenge is completed. Returns the new streak, or
  /// null if today was already counted.
  int? registerStreakDay() {
    final today = dayKey(DateTime.now());
    if (_p.getString('streakLast') == today) return null;
    final next = streak + 1;
    _p.setInt('streak', next);
    _p.setString('streakLast', today);
    if (next > bestStreak) _p.setInt('bestStreak', next);
    return next;
  }

  // --------------------------------------------------------------- stats --

  int stat(String key) => _p.getInt('stat_$key') ?? 0;
  void addStat(String key, int n) => _p.setInt('stat_$key', stat(key) + n);
  void maxStat(String key, int v) {
    if (v > stat(key)) _p.setInt('stat_$key', v);
  }

  int claimedTier(String achievement) => _p.getInt('ach_$achievement') ?? 0;
  void setClaimedTier(String achievement, int tier) => _p.setInt('ach_$achievement', tier);

  // ----------------------------------------------------------- cosmetics --

  Set<String> get ownedSkins => {'classic', ...?_p.getStringList('skins')};
  void addSkin(String id) => _p.setStringList('skins', (ownedSkins..add(id)).toList());
  String get skin => _p.getString('skin') ?? 'classic';
  set skin(String v) => _p.setString('skin', v);

  Set<String> get ownedThemes => {'wood', 'dusk', ...?_p.getStringList('themes')};
  void addTheme(String id) => _p.setStringList('themes', (ownedThemes..add(id)).toList());
  String get theme => _p.getString('theme') ?? 'wood';
  set theme(String v) => _p.setString('theme', v);

  // ---------------------------------------------------------- onboarding --

  bool get seenOnboarding => _p.getBool('onboarding') ?? false;
  set seenOnboarding(bool v) => _p.setBool('onboarding', v);

  bool seenMechanic(String m) => _p.getBool('mech_$m') ?? false;
  void markMechanicSeen(String m) => _p.setBool('mech_$m', true);

  // ------------------------------------------------------------ reminder --

  bool get reminderOn => _p.getBool('reminderOn') ?? false;
  set reminderOn(bool v) => _p.setBool('reminderOn', v);
  int get reminderHour => _p.getInt('reminderH') ?? 19;
  int get reminderMinute => _p.getInt('reminderM') ?? 0;
  void setReminderTime(int h, int m) {
    _p.setInt('reminderH', h);
    _p.setInt('reminderM', m);
  }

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
