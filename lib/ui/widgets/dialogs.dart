import 'package:flutter/material.dart';

import '../../config.dart';
import '../../game/game_controller.dart';
import '../../game/level_config.dart';
import '../../l10n/l10n.dart';
import '../../services/ads_service.dart';
import '../../services/audio_service.dart';
import '../../services/storage.dart';
import '../theme.dart';
import 'block_tile.dart';
import 'common.dart';
import 'fx.dart';

class _Title extends StatelessWidget {
  const _Title(this.text, {this.color = Colors.white});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Text(
        text.toUpperCase(),
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 28,
          fontFamily: AppFonts.display, fontWeight: FontWeight.w700,
          color: color,
          letterSpacing: 1,
          shadows: const [Shadow(color: Color(0x66000000), offset: Offset(0, 3))],
        ),
      );
}

const _green = (AppColors.good, AppColors.goodDark);
const _blue = (Color(0xFF6FA8FF), Color(0xFF3A6FD0));
const _purple = (Color(0xFFE07A3C), Color(0xFF9A4A1C));

PuffyButton _btn(String text, (Color, Color) c, VoidCallback? onTap, {IconData? icon, double height = 56}) =>
    PuffyButton(
      width: double.infinity,
      height: height,
      color: c.$1,
      shade: c.$2,
      onTap: onTap,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[Icon(icon, size: 26), const SizedBox(width: 8)],
          Flexible(child: Text(text.toUpperCase(), overflow: TextOverflow.ellipsis)),
        ],
      ),
    );

/// Pause menu. Audio/language live in Settings to avoid duplicate controls.
class PauseDialog extends StatelessWidget {
  const PauseDialog({super.key, required this.onRestart, required this.onHome, required this.onSettings});
  final VoidCallback onRestart;
  final VoidCallback onHome;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    void close(VoidCallback then) {
      Navigator.pop(context);
      then();
    }

    return GlassCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Title(tr('paused')),
          const SizedBox(height: 20),
          _btn(tr('resume'), _green, () => Navigator.pop(context), icon: Icons.play_arrow_rounded),
          const SizedBox(height: 12),
          _btn(tr('settings'), _blue, () => close(onSettings), icon: Icons.settings_rounded),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: PuffyButton(
                  onTap: () => close(onRestart),
                  child: const Icon(Icons.refresh_rounded, size: 30),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: PuffyButton(
                  color: _purple.$1,
                  shade: _purple.$2,
                  onTap: () => close(onHome),
                  child: const Icon(Icons.home_rounded, size: 30),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class LevelCompleteDialog extends StatefulWidget {
  const LevelCompleteDialog({
    super.key,
    required this.game,
    required this.onNext,
    required this.onReplay,
    required this.onHome,
  });
  final GameController game;
  final VoidCallback onNext;
  final VoidCallback onReplay;
  final VoidCallback onHome;

  @override
  State<LevelCompleteDialog> createState() => _LevelCompleteDialogState();
}

class _LevelCompleteDialogState extends State<LevelCompleteDialog> {
  @override
  void initState() {
    super.initState();
    AudioService.instance.play(Sfx.level);
    for (var i = 0; i < widget.game.lastStars; i++) {
      Future.delayed(Duration(milliseconds: 450 + i * 260), () => AudioService.instance.play(Sfx.star, volume: 0.6));
    }
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    return GlassCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Title('${tr('level')} ${game.level}', color: AppColors.accent),
          _Title(game.config.isBoss ? tr('bossDefeated') : tr('complete')),
          const SizedBox(height: 12),
          SizedBox(
            height: 92,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < 3; i++)
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: Duration(milliseconds: 700 + i * 260),
                    curve: Interval(0.35 + i * 0.12, 1, curve: Curves.elasticOut),
                    builder: (_, v, _) => Transform.rotate(
                      angle: (1 - v) * 1.2,
                      child: Transform.scale(
                        scale: v,
                        child: Padding(
                          padding: EdgeInsets.only(bottom: i == 1 ? 18 : 0),
                          child: Icon(
                            Icons.star_rounded,
                            size: i == 1 ? 74 : 56,
                            color: i < game.lastStars ? AppColors.accent : Colors.white24,
                            shadows: const [Shadow(color: Color(0x66000000), offset: Offset(0, 3))],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Pulse(
            amount: 0.05,
            child: game.config.isBoss
                ? const Text('🏆', style: TextStyle(fontSize: 52))
                : TilePaint(exp: game.config.goalExp, size: 60, glow: true),
          ),
          if (game.lastUnlocks.isNotEmpty) ...[
            const SizedBox(height: 12),
            Entrance(
              delay: const Duration(milliseconds: 900),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFFFF7AD9), Color(0xFFE07A3C)]),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: const [BoxShadow(color: Color(0x66FF7AD9), blurRadius: 14)],
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.lock_open_rounded, color: Colors.white, size: 20),
                        const SizedBox(width: 6),
                        Text(tr('newUnlocks').toUpperCase(),
                            style: const TextStyle(color: Colors.white, fontFamily: AppFonts.display, fontWeight: FontWeight.w700, letterSpacing: 1.2)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      game.lastUnlocks.map(tr).join('  •  '),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          _row(tr('score'), CountUp(value: game.score, style: _valueStyle)),
          _row(tr('moves'), Text('${game.moves}', style: _valueStyle)),
          _row(
            tr('reward'),
            CountUp(key: ValueKey(game.lastCoins), value: game.lastCoins, prefix: '+', style: _valueStyle),
            icon: Icons.monetization_on_rounded,
          ),
          const SizedBox(height: 12),
          DoubleRewardButton(
            amount: game.lastCoins,
            onDoubled: () => setState(() {
              Storage.instance.coins = Storage.instance.coins + game.lastCoins;
              game.lastCoins *= 2;
            }),
          ),
          const SizedBox(height: 12),
          Shimmer(
            child: _btn(tr('nextLevel'), _green, () {
              Navigator.pop(context);
              widget.onNext();
            }, icon: Icons.arrow_forward_rounded),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _btn(tr('home'), _purple, () {
                  Navigator.pop(context);
                  widget.onHome();
                }, icon: Icons.home_rounded, height: 48),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _btn(tr('replay'), _blue, () {
                  Navigator.pop(context);
                  widget.onReplay();
                }, icon: Icons.replay_rounded, height: 48),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static const _valueStyle = TextStyle(color: Colors.white, fontSize: 18, fontFamily: AppFonts.display, fontWeight: FontWeight.w700);

  Widget _row(String k, Widget v, {IconData? icon}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Text(k, style: const TextStyle(color: AppColors.textDim, fontSize: 17, fontWeight: FontWeight.w700)),
            const Spacer(),
            if (icon != null) Icon(icon, color: AppColors.accent, size: 20),
            if (icon != null) const SizedBox(width: 4),
            v,
          ],
        ),
      );
}

class GameOverDialog extends StatelessWidget {
  const GameOverDialog({
    super.key,
    required this.game,
    required this.onRevive,
    required this.onRestart,
    required this.onHome,
  });
  final GameController game;
  final VoidCallback onRevive;
  final VoidCallback onRestart;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    final canRevive = game.canRevive;
    final subtitle = switch (game.mode) {
      GameMode.daily => tr('dailyChallenge'),
      GameMode.endless => tr('endless'),
      GameMode.timeAttack => tr('timeAttack'),
      GameMode.level => '${tr('level')} ${game.level}',
    };
    return GlassCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Title(
            game.timeUp ? tr('timeUp') : (game.outOfMoves ? tr('outOfMoves') : tr('boardFull')),
            color: game.timeUp ? AppColors.accent : AppColors.danger,
          ),
          const SizedBox(height: 10),
          Text(subtitle, style: const TextStyle(color: AppColors.textDim, fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          CountUp(
            value: game.score,
            style: const TextStyle(color: Colors.white, fontSize: 44, fontFamily: AppFonts.display, fontWeight: FontWeight.w700),
          ),
          if (game.newBest)
            Pulse(
              child: Container(
                margin: const EdgeInsets.only(top: 4),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(12)),
                child: Text(tr('newBest').toUpperCase(),
                    style: const TextStyle(color: Color(0xFF5A3A00), fontFamily: AppFonts.display, fontWeight: FontWeight.w700)),
              ),
            )
          else if (!game.isDaily)
            Text('${tr('best')} ${formatScore(game.best)}',
                style: const TextStyle(color: AppColors.accent, fontSize: 16, fontWeight: FontWeight.w800)),
          if (game.isScoreMode && game.lastCoins > 0) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.monetization_on_rounded, color: AppColors.accent, size: 20),
                CountUp(
                  value: game.lastCoins,
                  prefix: ' +',
                  style: const TextStyle(color: Colors.white, fontSize: 18, fontFamily: AppFonts.display, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ],
          const SizedBox(height: 20),
          if (!game.revived && game.mode != GameMode.timeAttack)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: PuffyButton(
                width: double.infinity,
                color: AppColors.good,
                shade: AppColors.goodDark,
                onTap: canRevive
                    ? () {
                        Navigator.pop(context);
                        onRevive();
                      }
                    : null,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text('${(game.outOfMoves ? tr('plusMoves') : tr('clearRows')).toUpperCase()}  ',
                          overflow: TextOverflow.ellipsis),
                    ),
                    const Icon(Icons.monetization_on_rounded, color: AppColors.accent),
                    Text(' ${GameController.reviveCost}'),
                  ],
                ),
              ),
            ),
          _btn(tr('tryAgain'), (AppColors.accent, AppColors.accentDark), () {
            Navigator.pop(context);
            onRestart();
          }, icon: Icons.refresh_rounded),
          const SizedBox(height: 12),
          _btn(tr('home'), _purple, () {
            Navigator.pop(context);
            onHome();
          }, icon: Icons.home_rounded),
        ],
      ),
    );
  }
}

/// Offered (never forced) when a booster runs out. The booster is granted
/// only after the rewarded video reports the reward as earned.
class BoosterAdDialog extends StatefulWidget {
  const BoosterAdDialog({super.key, this.booster});

  /// The booster to refill; null means a Hint.
  final Booster? booster;

  @override
  State<BoosterAdDialog> createState() => _BoosterAdDialogState();
}

class _BoosterAdDialogState extends State<BoosterAdDialog> {
  bool _watching = false;
  final ads = AdsService.instance;

  @override
  void initState() {
    super.initState();
    ads.addListener(_refresh);
  }

  @override
  void dispose() {
    ads.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _watch() async {
    if (!ads.rewardedReady) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(tr('adNotReady')), behavior: SnackBarBehavior.floating));
      return;
    }
    setState(() => _watching = true);
    final earned = await ads.showRewarded();
    if (!mounted) return;
    Navigator.pop(context, earned);
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.booster;
    final name = b == null ? tr('hint') : tr(b.name);
    final icon = b == null ? Icons.lightbulb_rounded : boosterIcon(b);
    return GlassCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 130,
            child: Stack(
              alignment: Alignment.center,
              children: [
                const SunRays(size: 190, color: Color(0xFFFFD36B)),
                Pulse(
                  child: Container(
                    width: 86,
                    height: 86,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(colors: [Color(0xFFFFB347), AppColors.textShadow]),
                      boxShadow: [BoxShadow(color: const Color(0xFFFFB347).withAlpha(150), blurRadius: 24)],
                    ),
                    child: Icon(icon, color: Colors.white, size: 46),
                  ),
                ),
                Positioned(
                  right: 70,
                  top: 18,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: AppColors.good, borderRadius: BorderRadius.circular(10)),
                    child: Text('+${AppConfig.boostersPerAd}',
                        style: const TextStyle(color: Colors.white, fontFamily: AppFonts.display, fontWeight: FontWeight.w700, fontSize: 16)),
                  ),
                ),
              ],
            ),
          ),
          _Title(tr('outOf', {'name': name})),
          const SizedBox(height: 8),
          Text(
            tr('watchAdFor', {'n': AppConfig.boostersPerAd, 'name': name}),
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textDim, fontSize: 16, fontWeight: FontWeight.w600, height: 1.35),
          ),
          const SizedBox(height: 20),
          Shimmer(
            child: PuffyButton(
              width: double.infinity,
              height: 58,
              color: AppColors.good,
              shade: AppColors.goodDark,
              onTap: _watching ? null : _watch,
              child: _watching
                  ? const SizedBox(
                      width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white))
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.smart_display_rounded, size: 28),
                        const SizedBox(width: 8),
                        Flexible(child: Text(tr('watchAd').toUpperCase(), overflow: TextOverflow.ellipsis)),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: _watching ? null : () => Navigator.pop(context, false),
            child: Text(tr('noThanks'),
                style: const TextStyle(color: AppColors.textDim, fontWeight: FontWeight.w800, fontSize: 16)),
          ),
        ],
      ),
    );
  }
}

/// Introduces a block type the first time it shows up in a level.
class MechanicIntroDialog extends StatelessWidget {
  const MechanicIntroDialog({super.key, required this.mechanic});
  final Mechanic mechanic;

  @override
  Widget build(BuildContext context) {
    final Widget demo = switch (mechanic) {
      Mechanic.ice => const Row(mainAxisSize: MainAxisSize.min, children: [
          TilePaint(exp: 4, size: 58, ice: 2),
          SizedBox(width: 10),
          Icon(Icons.arrow_forward_rounded, color: Colors.white),
          SizedBox(width: 10),
          TilePaint(exp: 4, size: 58, ice: 1),
          SizedBox(width: 10),
          Icon(Icons.arrow_forward_rounded, color: Colors.white),
          SizedBox(width: 10),
          TilePaint(exp: 4, size: 58),
        ]),
      Mechanic.bomb => const TilePaint(exp: 5, size: 78, bomb: true, glow: true),
      Mechanic.locked => const Row(mainAxisSize: MainAxisSize.min, children: [
          TilePaint(exp: 3, size: 62, lockExp: 7),
          SizedBox(width: 12),
          Icon(Icons.key_rounded, color: AppColors.accent, size: 30),
          SizedBox(width: 12),
          TilePaint(exp: 7, size: 62, glow: true),
        ]),
      Mechanic.wild => const Row(mainAxisSize: MainAxisSize.min, children: [
          TilePaint(exp: 0, size: 58, wild: true),
          SizedBox(width: 8),
          Icon(Icons.add_rounded, color: Colors.white),
          SizedBox(width: 8),
          TilePaint(exp: 6, size: 58),
          SizedBox(width: 8),
          Icon(Icons.arrow_forward_rounded, color: Colors.white),
          SizedBox(width: 8),
          TilePaint(exp: 7, size: 62, glow: true),
        ]),
      Mechanic.boss => const Padding(
          padding: EdgeInsets.only(top: 14),
          child: TilePaint(exp: 0, size: 84, bossHp: 6, bossMaxHp: 10),
        ),
      Mechanic.gravity => const Column(mainAxisSize: MainAxisSize.min, children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            TilePaint(exp: 2, size: 40),
            SizedBox(width: 6),
            TilePaint(exp: 3, size: 40),
            SizedBox(width: 6),
            TilePaint(exp: 1, size: 40),
          ]),
          Icon(Icons.keyboard_double_arrow_down_rounded, color: Color(0xFF6FC3FF), size: 40),
        ]),
    };
    return GlassCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(color: AppColors.danger, borderRadius: BorderRadius.circular(12)),
            child: Text(tr('newMechanic').toUpperCase(),
                style: const TextStyle(color: Colors.white, fontFamily: AppFonts.display, fontWeight: FontWeight.w700, letterSpacing: 1.4)),
          ),
          const SizedBox(height: 12),
          _Title(tr('mech_${mechanic.name}')),
          const SizedBox(height: 16),
          SizedBox(
            height: 120,
            child: Stack(
              alignment: Alignment.center,
              children: [const SunRays(size: 200, color: Color(0xFFFFD36B)), Pulse(amount: 0.04, child: demo)],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            tr('mech_${mechanic.name}_d'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 16.5, height: 1.4, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 20),
          _btn(tr('gotIt'), _green, () => Navigator.pop(context)),
        ],
      ),
    );
  }
}

IconData boosterIcon(Booster b) => switch (b) {
      Booster.undo => Icons.undo_rounded,
      Booster.smash => Icons.gavel_rounded,
      Booster.swap => Icons.swap_horiz_rounded,
      Booster.freeze => Icons.ac_unit_rounded,
    };

/// Optional rewarded video that doubles a win's coins. Only pays out when
/// the video reports the reward as earned; disappears after use.
class DoubleRewardButton extends StatefulWidget {
  const DoubleRewardButton({super.key, required this.amount, required this.onDoubled});
  final int amount;
  final VoidCallback onDoubled;

  @override
  State<DoubleRewardButton> createState() => _DoubleRewardButtonState();
}

class _DoubleRewardButtonState extends State<DoubleRewardButton> {
  bool _busy = false;
  bool _done = false;

  Future<void> _watch() async {
    final ads = AdsService.instance;
    if (!ads.rewardedReady) {
      ads.showRewarded(); // starts loading
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(tr('adNotReady')), behavior: SnackBarBehavior.floating));
      return;
    }
    setState(() => _busy = true);
    final earned = await ads.showRewarded();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _done = earned;
    });
    if (earned) {
      AudioService.instance.play(Sfx.coin);
      AudioService.instance.haptic();
      widget.onDoubled();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.amount <= 0) return const SizedBox.shrink();
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
      child: _done
          ? Container(
              key: const ValueKey('done'),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(color: AppColors.good, borderRadius: BorderRadius.circular(14)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
                  const SizedBox(width: 6),
                  Text(tr('doubled'), style: const TextStyle(color: Colors.white, fontFamily: AppFonts.display, fontWeight: FontWeight.w700)),
                ],
              ),
            )
          : Pulse(
              key: const ValueKey('btn'),
              amount: 0.04,
              child: PuffyButton(
                width: double.infinity,
                height: 50,
                color: const Color(0xFFFF7AD9),
                shade: const Color(0xFFC23D98),
                onTap: _busy ? null : _watch,
                child: _busy
                    ? const SizedBox(
                        width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white))
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.smart_display_rounded, size: 24),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text('${tr('doubleReward')}  +${widget.amount}',
                                overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17)),
                          ),
                        ],
                      ),
              ),
            ),
    );
  }
}