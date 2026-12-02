import 'package:flutter/material.dart';

import '../../config.dart';
import '../../game/game_controller.dart';
import '../../l10n/l10n.dart';
import '../../services/ads_service.dart';
import '../../services/audio_service.dart';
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
          fontWeight: FontWeight.w900,
          color: color,
          letterSpacing: 1,
          shadows: const [Shadow(color: Color(0x66000000), offset: Offset(0, 3))],
        ),
      );
}

const _green = (AppColors.good, Color(0xFF1E9E66));
const _blue = (Color(0xFF6FA8FF), Color(0xFF3A6FD0));
const _purple = (Color(0xFFB07CFF), Color(0xFF7A4BD6));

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
  const LevelCompleteDialog({super.key, required this.game, required this.onNext});
  final GameController game;
  final VoidCallback onNext;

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
          _Title(tr('complete')),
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
          Pulse(amount: 0.05, child: TilePaint(exp: game.config.goalExp, size: 60, glow: true)),
          const SizedBox(height: 14),
          _row(tr('score'), CountUp(value: game.score, style: _valueStyle)),
          _row(tr('moves'), Text('${game.moves}', style: _valueStyle)),
          _row(tr('reward'), CountUp(value: game.lastCoins, prefix: '+', style: _valueStyle),
              icon: Icons.monetization_on_rounded),
          const SizedBox(height: 18),
          Shimmer(
            child: _btn(tr('nextLevel'), _green, () {
              Navigator.pop(context);
              widget.onNext();
            }, icon: Icons.arrow_forward_rounded),
          ),
        ],
      ),
    );
  }

  static const _valueStyle = TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900);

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
    final canRevive = !game.revived && game.coins >= GameController.reviveCost;
    return GlassCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Title(tr('boardFull'), color: AppColors.danger),
          const SizedBox(height: 10),
          Text(game.isDaily ? tr('dailyChallenge') : '${tr('level')} ${game.level}',
              style: const TextStyle(color: AppColors.textDim, fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          CountUp(
            value: game.score,
            style: const TextStyle(color: Colors.white, fontSize: 44, fontWeight: FontWeight.w900),
          ),
          if (!game.isDaily)
            Text('${tr('best')} ${formatScore(game.best)}',
                style: const TextStyle(color: AppColors.accent, fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 20),
          if (!game.revived)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: PuffyButton(
                width: double.infinity,
                color: AppColors.good,
                shade: const Color(0xFF1E9E66),
                onTap: canRevive
                    ? () {
                        Navigator.pop(context);
                        onRevive();
                      }
                    : null,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(child: Text('${tr('clearRows').toUpperCase()}  ', overflow: TextOverflow.ellipsis)),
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
  const BoosterAdDialog({super.key, required this.booster});
  final Booster booster;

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
    final name = tr(widget.booster.name);
    final icon = widget.booster == Booster.undo ? Icons.undo_rounded : Icons.gavel_rounded;
    return GlassCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 130,
            child: Stack(
              alignment: Alignment.center,
              children: [
                const SunRays(size: 190, color: Color(0xFFB794FF)),
                Pulse(
                  child: Container(
                    width: 86,
                    height: 86,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(colors: [Color(0xFF9D8CFF), Color(0xFF6A4FE8)]),
                      boxShadow: [BoxShadow(color: const Color(0xFF9D8CFF).withAlpha(150), blurRadius: 24)],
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
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16)),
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
              shade: const Color(0xFF1E9E66),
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

class HowToPlayDialog extends StatelessWidget {
  const HowToPlayDialog({super.key});

  @override
  Widget build(BuildContext context) {
    Widget step(int i, IconData icon, String text) => Entrance(
          delay: Duration(milliseconds: 120 + i * 90),
          offset: const Offset(24, 0),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: AppColors.accent, size: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(text,
                      style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.3, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ),
        );
    return GlassCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Title(tr('howToPlay')),
          const SizedBox(height: 14),
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TilePaint(exp: 3, size: 44),
              SizedBox(width: 6),
              Icon(Icons.add_rounded, color: Colors.white),
              SizedBox(width: 6),
              TilePaint(exp: 3, size: 44),
              SizedBox(width: 6),
              Icon(Icons.arrow_forward_rounded, color: Colors.white),
              SizedBox(width: 6),
              Pulse(child: TilePaint(exp: 4, size: 50, glow: true)),
            ],
          ),
          const SizedBox(height: 10),
          step(0, Icons.swipe_rounded, tr('how1')),
          step(1, Icons.merge_rounded, tr('how2')),
          step(2, Icons.bolt_rounded, tr('how3')),
          step(3, Icons.vertical_align_top_rounded, tr('how4')),
          step(4, Icons.flag_rounded, tr('how5')),
          const SizedBox(height: 14),
          _btn(tr('gotIt'), _green, () => Navigator.pop(context)),
        ],
      ),
    );
  }
}
