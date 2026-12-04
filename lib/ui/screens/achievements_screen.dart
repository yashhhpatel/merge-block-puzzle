import 'package:flutter/material.dart';

import '../../game/progression.dart';
import '../../l10n/l10n.dart';
import '../../services/audio_service.dart';
import '../../services/storage.dart';
import '../theme.dart';
import '../widgets/block_tile.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';
import '../widgets/sub_page.dart';

/// Highlights (highest block, longest combo, daily streak), tiered
/// achievements with coin rewards, and lifetime stats.
class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  final s = Storage.instance;

  void _claim(AchievementDef a) {
    final claimed = s.claimedTier(a.id);
    final reward = a.reward(claimed);
    s.setClaimedTier(a.id, claimed + 1);
    s.coins = s.coins + reward;
    AudioService.instance.play(Sfx.coin);
    AudioService.instance.haptic();
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text('+$reward ${tr('coins')}'), behavior: SnackBarBehavior.floating));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return SubPage(
      title: tr('achievements'),
      trailing: StatPill(icon: Icons.monetization_on_rounded, label: '${s.coins}'),
      children: [
        Row(
          children: [
            Expanded(
              child: _Highlight(
                label: tr('highestBlock'),
                child: s.highestTileExp == 0
                    ? const Text('-', style: _big)
                    : TilePaint(exp: s.highestTileExp, size: 46, glow: true),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Highlight(
                label: tr('longestCombo'),
                child: Text('${s.stat('combo')}x', style: _big.copyWith(color: const Color(0xFF6FC3FF))),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Highlight(
                label: tr('dailyStreak'),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('🔥', style: TextStyle(fontSize: 26)),
                    Text('${s.streak}', style: _big.copyWith(color: const Color(0xFFFF9F43))),
                  ],
                ),
              ),
            ),
          ],
        ),
        SectionLabel(tr('achievements')),
        for (final a in Achievements.all) Padding(padding: const EdgeInsets.only(bottom: 10), child: _row(a)),
        SectionLabel(tr('stats')),
        RowGroup(rows: [
          _stat(tr('bestScore'), formatScore(s.bestScore)),
          _stat(tr('levelsCleared'), '${s.unlockedLevel - 1}'),
          _stat(tr('stars'), '${s.totalStars}'),
          _stat(tr('bestStreak'), '${s.bestStreak}'),
          _stat(tr('challengesDone'), '${s.dailyDone.length}'),
          _stat(tr('totalMerges'), formatScore(s.totalMerges)),
          _stat(tr('bestEndless'), formatScore(s.stat('bestEndless'))),
          _stat(tr('bestTimeAttack'), formatScore(s.stat('bestTimeAttack'))),
          _stat(tr('gamesPlayed'), '${s.gamesPlayed}'),
        ]),
      ],
    );
  }

  static const _big = TextStyle(color: Colors.white, fontSize: 28, fontFamily: AppFonts.display, fontWeight: FontWeight.w700, height: 1.1);

  Widget _stat(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          Expanded(
            child: Text(k, style: const TextStyle(color: AppColors.textDim, fontSize: 15.5, fontWeight: FontWeight.w700)),
          ),
          Text(v, style: const TextStyle(color: Colors.white, fontSize: 16, fontFamily: AppFonts.display, fontWeight: FontWeight.w700)),
        ]),
      );

  Widget _row(AchievementDef a) {
    final reached = a.reached(s);
    final claimed = s.claimedTier(a.id);
    final maxed = claimed >= a.tiers.length;
    final shownTier = maxed ? a.tiers.length - 1 : claimed;
    final target = a.tiers[shownTier];
    final value = a.value(s);
    final progress = maxed ? 1.0 : (value / target).clamp(0.0, 1.0);
    final canClaim = reached > claimed;
    final targetText = a.isBlock ? formatValue(target) : formatScore(target);
    final valueText = a.isBlock ? (value == 0 ? '-' : formatValue(value)) : formatScore(value);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: canClaim ? const Color(0x33FFC94A) : const Color(0x4D000000),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: canClaim ? AppColors.accent : AppColors.panelBorder, width: canClaim ? 2 : 1),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: maxed
                    ? const [Color(0xFFFFE08A), Color(0xFFE08A00)]
                    : const [Color(0xFFFFB347), AppColors.textShadow],
              ),
            ),
            child: Icon(a.icon, color: Colors.white, size: 26),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(tr(a.titleKey),
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontSize: 16, fontFamily: AppFonts.display, fontWeight: FontWeight.w700)),
                    ),
                    const SizedBox(width: 6),
                    for (var i = 0; i < a.tiers.length; i++)
                      Icon(Icons.star_rounded, size: 14, color: i < claimed ? AppColors.accent : Colors.white24),
                  ],
                ),
                Text(tr(a.descKey, {'v': targetText}),
                    style: const TextStyle(color: AppColors.textDim, fontSize: 13, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: progress),
                          duration: const Duration(milliseconds: 700),
                          curve: Curves.easeOutCubic,
                          builder: (_, v, _) => LinearProgressIndicator(
                            value: v,
                            minHeight: 7,
                            backgroundColor: Colors.white12,
                            color: maxed ? AppColors.accent : AppColors.good,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text('$valueText / $targetText',
                        style: const TextStyle(color: AppColors.textDim, fontSize: 12, fontWeight: FontWeight.w700)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (canClaim)
            Pulse(
              amount: 0.06,
              child: PuffyButton(
                width: 76,
                height: 40,
                radius: 12,
                color: AppColors.good,
                shade: AppColors.goodDark,
                onTap: () => _claim(a),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(tr('claim'), style: const TextStyle(fontSize: 13)),
                    Text('+${a.reward(claimed)}', style: const TextStyle(fontSize: 11)),
                  ],
                ),
              ),
            )
          else if (maxed)
            const Icon(Icons.verified_rounded, color: AppColors.accent, size: 30),
        ],
      ),
    );
  }
}

class _Highlight extends StatelessWidget {
  const _Highlight({required this.label, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
        child: Column(
          children: [
            SizedBox(height: 50, child: Center(child: child)),
            const SizedBox(height: 6),
            Text(label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: const TextStyle(color: AppColors.textDim, fontSize: 12, fontWeight: FontWeight.w800)),
          ],
        ),
      );
}
