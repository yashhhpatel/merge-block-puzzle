import 'package:flutter/material.dart';

import '../../game/game_controller.dart';
import '../../l10n/l10n.dart';
import '../../services/audio_service.dart';
import '../../services/notification_service.dart';
import '../../services/storage.dart';
import '../widgets/dialogs.dart';
import '../theme.dart';
import '../widgets/block_tile.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';
import 'daily_screen.dart';

/// Shown after a Daily Challenge win (once the interstitial has closed):
/// first a celebration, then the reward reveal.
class CelebrationScreen extends StatefulWidget {
  const CelebrationScreen({super.key, required this.game});
  final GameController game;

  @override
  State<CelebrationScreen> createState() => _CelebrationScreenState();
}

class _CelebrationScreenState extends State<CelebrationScreen> {
  bool _showReward = false;

  GameController get g => widget.game;

  @override
  void initState() {
    super.initState();
    AudioService.instance.play(Sfx.celebrate);
    AudioService.instance.haptic(true);
    // Today is done: next reminder tomorrow.
    NotificationService.instance.reschedule();
  }

  void _toReward() {
    AudioService.instance.play(Sfx.whoosh, volume: 0.6);
    Future.delayed(const Duration(milliseconds: 380), () => AudioService.instance.play(Sfx.star));
    setState(() => _showReward = true);
  }

  void _collect() {
    AudioService.instance.play(Sfx.coin);
    AudioService.instance.haptic();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _showReward,
      child: Scaffold(
        body: GameBackground(
          child: Stack(
            children: [
              const Positioned.fill(child: Confetti(count: 110)),
              SafeArea(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 450),
                      switchInCurve: Curves.easeOutBack,
                      transitionBuilder: (child, a) => FadeTransition(
                        opacity: a,
                        child: ScaleTransition(scale: Tween(begin: 0.8, end: 1.0).animate(a), child: child),
                      ),
                      child: _showReward ? _reward() : _celebration(),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _celebration() {
    final loc = MaterialLocalizations.of(context);
    final diff = g.config.difficulty!;
    return Column(
      key: const ValueKey('celebrate'),
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 230,
          child: Stack(
            alignment: Alignment.center,
            children: [
              const SunRays(size: 320),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 900),
                curve: Curves.elasticOut,
                builder: (_, v, child) => Transform.scale(scale: v, child: child),
                child: const Icon(Icons.emoji_events_rounded, size: 150, color: AppColors.accent, shadows: [
                  Shadow(color: Color(0x99000000), offset: Offset(0, 8), blurRadius: 12),
                ]),
              ),
            ],
          ),
        ),
        Entrance(
          delay: const Duration(milliseconds: 250),
          child: Text(
            tr('challengeComplete'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 32,
              fontFamily: AppFonts.display, fontWeight: FontWeight.w700,
              shadows: [Shadow(color: AppColors.textShadow, offset: Offset(0, 4))],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Entrance(
          delay: const Duration(milliseconds: 380),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(loc.formatMediumDate(g.dailyDate!),
                  style: const TextStyle(color: AppColors.textDim, fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: difficultyColor(diff).withAlpha(60),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(difficultyLabel(diff),
                    style: TextStyle(color: difficultyColor(diff), fontFamily: AppFonts.display, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Entrance(
          delay: const Duration(milliseconds: 500),
          child: GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
            child: Row(
              children: [
                TilePaint(exp: g.config.goalExp, size: 54, glow: true),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr('score'),
                          style: const TextStyle(color: AppColors.textDim, fontWeight: FontWeight.w700)),
                      CountUp(
                        value: g.score,
                        style: const TextStyle(color: Colors.white, fontSize: 30, fontFamily: AppFonts.display, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
                Column(
                  children: [
                    Text(tr('moves'), style: const TextStyle(color: AppColors.textDim, fontWeight: FontWeight.w700)),
                    Text('${g.moves}',
                        style: const TextStyle(color: Colors.white, fontSize: 22, fontFamily: AppFonts.display, fontWeight: FontWeight.w700)),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        Entrance(
          delay: const Duration(milliseconds: 650),
          child: Shimmer(
            child: PuffyButton(
              width: double.infinity,
              height: 58,
              color: AppColors.good,
              shade: AppColors.goodDark,
              onTap: _toReward,
              child: Text(tr('continueBtn').toUpperCase()),
            ),
          ),
        ),
      ],
    );
  }

  Widget _reward() {
    final booster = g.lastBoosterReward;
    return Column(
      key: const ValueKey('reward'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          tr('yourReward'),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 32,
            fontFamily: AppFonts.display, fontWeight: FontWeight.w700,
            shadows: [Shadow(color: AppColors.textShadow, offset: Offset(0, 4))],
          ),
        ),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _RewardTile(
              key: ValueKey(g.lastCoins),
              delay: 0,
              icon: Icons.monetization_on_rounded,
              color: AppColors.accent,
              label: tr('coins'),
              amount: g.lastCoins,
            ),
            if (booster != null) ...[
              const SizedBox(width: 16),
              _RewardTile(
                delay: 250,
                icon: boosterIcon(booster),
                color: const Color(0xFFFF7AD9),
                label: tr(booster.name),
                amount: 1,
              ),
            ],
          ],
        ),        if (g.lastStreakCoins > 0) ...[
          const SizedBox(height: 16),
          Entrance(
            delay: const Duration(milliseconds: 450),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFFFF9F43), Color(0xFFFF6B6B)]),
                borderRadius: BorderRadius.circular(16),
                boxShadow: const [BoxShadow(color: Color(0x66FF9F43), blurRadius: 16)],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('🔥', style: TextStyle(fontSize: 22)),
                  const SizedBox(width: 8),
                  Text('${tr('streakDays', {'n': g.lastStreak ?? 0})} • ${tr('streakBonus')} +${g.lastStreakCoins}',
                      style: const TextStyle(color: Colors.white, fontFamily: AppFonts.display, fontWeight: FontWeight.w700, fontSize: 15)),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 20),
        Entrance(
          delay: const Duration(milliseconds: 400),
          child: DoubleRewardButton(
            amount: g.lastCoins,
            onDoubled: () => setState(() {
              Storage.instance.coins = Storage.instance.coins + g.lastCoins;
              g.lastCoins *= 2;
            }),
          ),
        ),
        const SizedBox(height: 14),
        Entrance(
          delay: const Duration(milliseconds: 500),
          child: Pulse(
            amount: 0.04,
            child: PuffyButton(
              width: double.infinity,
              height: 60,
              onTap: _collect,
              child: Text(tr('collect').toUpperCase(), style: const TextStyle(fontSize: 22)),
            ),
          ),
        ),
      ],
    );
  }
}

class _RewardTile extends StatelessWidget {
  const _RewardTile({
    super.key,
    required this.delay,
    required this.icon,
    required this.color,
    required this.label,
    required this.amount,
  });

  final int delay;
  final IconData icon;
  final Color color;
  final String label;
  final int amount;

  @override
  Widget build(BuildContext context) {
    return Entrance(
      delay: Duration(milliseconds: delay),
      offset: const Offset(0, 40),
      child: Container(
        width: 130,
        padding: const EdgeInsets.symmetric(vertical: 18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF6B4026), Color(0xFF3A2112)],
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: color.withAlpha(160), width: 2),
          boxShadow: [BoxShadow(color: color.withAlpha(80), blurRadius: 24)],
        ),
        child: Column(
          children: [
            SizedBox(
              height: 74,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SunRays(size: 120, color: color),
                  Icon(icon, size: 56, color: color, shadows: const [
                    Shadow(color: Color(0x88000000), offset: Offset(0, 4), blurRadius: 6),
                  ]),
                ],
              ),
            ),
            const SizedBox(height: 6),
            CountUp(
              value: amount,
              prefix: '+',
              style: const TextStyle(color: Colors.white, fontSize: 26, fontFamily: AppFonts.display, fontWeight: FontWeight.w700),
            ),
            Text(label, style: const TextStyle(color: AppColors.textDim, fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }
}
