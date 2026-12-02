import 'package:flutter/material.dart' show IconData, Icons;

import '../services/storage.dart';
import 'level_config.dart';

/// 7-day repeating reward track for consecutive Daily Challenges.
class StreakRewards {
  StreakRewards._();

  static const coins = [30, 50, 75, 100, 150, 200, 400];
  static const boosters = [0, 0, 1, 0, 0, 0, 2];

  static ({int coins, int boosters}) forDay(int streakDay) {
    final i = (streakDay - 1) % coins.length;
    return (coins: coins[i], boosters: boosters[i]);
  }
}

/// Features that open as the player reaches milestone levels.
class Unlocks {
  Unlocks._();

  static const Map<int, List<String>> byLevel = {
    Milestones.streak: ['streakRewards', 'skin_candy'],
    Milestones.ice: ['mech_ice'],
    Milestones.bomb: ['mech_bomb'],
    Milestones.themes: ['themes', 'mech_locked'],
    Milestones.wild: ['mech_wild'],
    Milestones.boss: ['mech_boss'],
    Milestones.gravity: ['mech_gravity'],
    Milestones.modes: ['modes'],
  };

  /// l10n keys of everything unlocked when going from [before] to [after].
  static List<String> between(int before, int after) => [
        for (final e in byLevel.entries)
          if (e.key > before && e.key <= after) ...e.value,
      ];

  /// Grants free rewards tied to milestones.
  static void grant(int before, int after) {
    if (before < Milestones.firstSkin && after >= Milestones.firstSkin) {
      Storage.instance.addSkin('candy');
    }
  }

  /// Next milestone after [level], for "coming up" teasers.
  static int? nextMilestone(int level) {
    for (final m in byLevel.keys) {
      if (m > level) return m;
    }
    return null;
  }
}

class AchievementDef {
  const AchievementDef({
    required this.id,
    required this.icon,
    required this.tiers,
    required this.value,
    this.isBlock = false,
  });

  final String id;
  final IconData icon;
  final List<int> tiers;
  final int Function(Storage s) value;

  /// Tier thresholds are exponents (shown as block values).
  final bool isBlock;

  String get titleKey => 'ach_$id';
  String get descKey => 'ach_${id}_d';

  int reward(int tier) => 50 * (tier + 1);

  /// Number of tiers reached (0..tiers.length).
  int reached(Storage s) {
    final v = value(s);
    return tiers.where((t) => v >= t).length;
  }
}

class Achievements {
  Achievements._();

  static final List<AchievementDef> all = [
    AchievementDef(
      id: 'highest',
      icon: Icons.workspace_premium_rounded,
      tiers: const [8, 10, 11, 13, 15],
      value: (s) => s.highestTileExp,
      isBlock: true,
    ),
    AchievementDef(id: 'combo', icon: Icons.bolt_rounded, tiers: const [2, 3, 4, 5, 6], value: (s) => s.stat('combo')),
    AchievementDef(id: 'streak', icon: Icons.local_fire_department_rounded, tiers: const [3, 7, 14, 30], value: (s) => s.bestStreak),
    AchievementDef(id: 'levels', icon: Icons.terrain_rounded, tiers: const [10, 25, 50, 100, 200], value: (s) => s.unlockedLevel - 1),
    AchievementDef(id: 'merges', icon: Icons.merge_rounded, tiers: const [100, 500, 2000, 10000], value: (s) => s.totalMerges),
    AchievementDef(id: 'daily', icon: Icons.calendar_month_rounded, tiers: const [1, 7, 30, 100], value: (s) => s.dailyDone.length),
    AchievementDef(id: 'ice', icon: Icons.ac_unit_rounded, tiers: const [10, 50, 200], value: (s) => s.stat('ice')),
    AchievementDef(id: 'bomb', icon: Icons.brightness_7_rounded, tiers: const [5, 25, 100], value: (s) => s.stat('bombs')),
    AchievementDef(id: 'boss', icon: Icons.shield_moon_rounded, tiers: const [1, 5, 20], value: (s) => s.stat('bosses')),
  ];

  /// Achievements with a reached-but-unclaimed tier.
  static int claimable(Storage s) =>
      all.where((a) => a.reached(s) > s.claimedTier(a.id)).length;
}
