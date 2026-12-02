import 'package:flutter/material.dart';

import '../../game/game_controller.dart';
import '../../services/audio_service.dart';
import '../../services/storage.dart';
import '../theme.dart';
import 'block_tile.dart';
import 'common.dart';

class _Title extends StatelessWidget {
  const _Title(this.text, {this.color = Colors.white});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 30,
          fontWeight: FontWeight.w900,
          color: color,
          letterSpacing: 1,
          shadows: const [Shadow(color: Color(0x66000000), offset: Offset(0, 3))],
        ),
      );
}

/// Pause menu with settings toggles.
class PauseDialog extends StatefulWidget {
  const PauseDialog({super.key, required this.onRestart, required this.onHome});
  final VoidCallback onRestart;
  final VoidCallback onHome;

  @override
  State<PauseDialog> createState() => _PauseDialogState();
}

class _PauseDialogState extends State<PauseDialog> {
  final s = Storage.instance;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const _Title('PAUSED'),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _Toggle(
                icon: s.music ? Icons.music_note_rounded : Icons.music_off_rounded,
                label: 'Music',
                on: s.music,
                onTap: () async {
                  await AudioService.instance.setMusic(!s.music);
                  setState(() {});
                },
              ),
              _Toggle(
                icon: s.sound ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                label: 'Sound',
                on: s.sound,
                onTap: () => setState(() => s.sound = !s.sound),
              ),
              _Toggle(
                icon: Icons.vibration_rounded,
                label: 'Haptics',
                on: s.haptics,
                onTap: () => setState(() => s.haptics = !s.haptics),
              ),
            ],
          ),
          const SizedBox(height: 22),
          PuffyButton(
            width: double.infinity,
            color: AppColors.good,
            shade: const Color(0xFF1E9E66),
            onTap: () => Navigator.pop(context),
            child: const Text('RESUME'),
          ),
          const SizedBox(height: 12),
          PuffyButton(
            width: double.infinity,
            color: const Color(0xFF6FA8FF),
            shade: const Color(0xFF3A6FD0),
            onTap: () {
              Navigator.pop(context);
              showPopDialog(context, const HowToPlayDialog());
            },
            child: const Text('HOW TO PLAY'),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: PuffyButton(
                  color: AppColors.accent,
                  onTap: () {
                    Navigator.pop(context);
                    widget.onRestart();
                  },
                  child: const Icon(Icons.refresh_rounded, size: 30),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: PuffyButton(
                  color: const Color(0xFFB07CFF),
                  shade: const Color(0xFF7A4BD6),
                  onTap: () {
                    Navigator.pop(context);
                    widget.onHome();
                  },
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

class SettingsDialog extends StatefulWidget {
  const SettingsDialog({super.key});

  @override
  State<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<SettingsDialog> {
  final s = Storage.instance;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const _Title('SETTINGS'),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _Toggle(
                icon: s.music ? Icons.music_note_rounded : Icons.music_off_rounded,
                label: 'Music',
                on: s.music,
                onTap: () async {
                  await AudioService.instance.setMusic(!s.music);
                  setState(() {});
                },
              ),
              _Toggle(
                icon: s.sound ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                label: 'Sound',
                on: s.sound,
                onTap: () => setState(() => s.sound = !s.sound),
              ),
              _Toggle(
                icon: Icons.vibration_rounded,
                label: 'Haptics',
                on: s.haptics,
                onTap: () => setState(() => s.haptics = !s.haptics),
              ),
            ],
          ),
          const SizedBox(height: 22),
          PuffyButton(
            width: double.infinity,
            color: AppColors.good,
            shade: const Color(0xFF1E9E66),
            onTap: () => Navigator.pop(context),
            child: const Text('CLOSE'),
          ),
        ],
      ),
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle({required this.icon, required this.label, required this.on, required this.onTap});
  final IconData icon;
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        PuffyButton(
          width: 64,
          height: 58,
          color: on ? AppColors.good : const Color(0xFF6B6F8A),
          shade: on ? const Color(0xFF1E9E66) : const Color(0xFF474A60),
          onTap: onTap,
          child: Icon(icon, size: 30),
        ),
        const SizedBox(height: 6),
        Text(label, style: const TextStyle(color: AppColors.textDim, fontWeight: FontWeight.w700)),
      ],
    );
  }
}

class LevelCompleteDialog extends StatelessWidget {
  const LevelCompleteDialog({super.key, required this.game, required this.onNext});
  final GameController game;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Title('LEVEL ${game.level}', color: AppColors.accent),
          const _Title('COMPLETE!'),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < 3; i++)
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: Duration(milliseconds: 500 + i * 250),
                  curve: Interval(i * 0.3, 1, curve: Curves.elasticOut),
                  builder: (_, v, _) => Transform.scale(
                    scale: v,
                    child: Padding(
                      padding: EdgeInsets.only(bottom: i == 1 ? 18 : 0),
                      child: Icon(
                        Icons.star_rounded,
                        size: i == 1 ? 72 : 56,
                        color: i < game.lastStars ? AppColors.accent : Colors.white24,
                        shadows: const [Shadow(color: Color(0x66000000), offset: Offset(0, 3))],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          TilePaint(exp: game.config.goalExp, size: 64, glow: true),
          const SizedBox(height: 16),
          _row('Score', formatScore(game.score)),
          _row('Moves', '${game.moves}'),
          _row('Reward', '+${game.lastCoins}', icon: Icons.monetization_on_rounded),
          const SizedBox(height: 20),
          PuffyButton(
            width: double.infinity,
            color: AppColors.good,
            shade: const Color(0xFF1E9E66),
            onTap: () {
              Navigator.pop(context);
              onNext();
            },
            child: const Text('NEXT LEVEL'),
          ),
        ],
      ),
    );
  }

  Widget _row(String k, String v, {IconData? icon}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Text(k, style: const TextStyle(color: AppColors.textDim, fontSize: 17, fontWeight: FontWeight.w700)),
            const Spacer(),
            if (icon != null) Icon(icon, color: AppColors.accent, size: 20),
            if (icon != null) const SizedBox(width: 4),
            Text(v, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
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
          const _Title('BOARD FULL!', color: AppColors.danger),
          const SizedBox(height: 10),
          Text('Level ${game.level}',
              style: const TextStyle(color: AppColors.textDim, fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(formatScore(game.score),
              style: const TextStyle(color: Colors.white, fontSize: 44, fontWeight: FontWeight.w900)),
          Text('Best ${formatScore(game.best)}',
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
                    const Text('CLEAR 3 ROWS  '),
                    const Icon(Icons.monetization_on_rounded, color: AppColors.accent),
                    Text(' ${GameController.reviveCost}'),
                  ],
                ),
              ),
            ),
          PuffyButton(
            width: double.infinity,
            onTap: () {
              Navigator.pop(context);
              onRestart();
            },
            child: const Text('TRY AGAIN'),
          ),
          const SizedBox(height: 12),
          PuffyButton(
            width: double.infinity,
            color: const Color(0xFFB07CFF),
            shade: const Color(0xFF7A4BD6),
            onTap: () {
              Navigator.pop(context);
              onHome();
            },
            child: const Text('HOME'),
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
    Widget step(IconData icon, String text) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: AppColors.accent, size: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Text(text,
                    style: const TextStyle(color: Colors.white, fontSize: 16, height: 1.3, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        );
    return GlassCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const _Title('HOW TO PLAY'),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const TilePaint(exp: 3, size: 46),
              const SizedBox(width: 6),
              const Icon(Icons.add_rounded, color: Colors.white),
              const SizedBox(width: 6),
              const TilePaint(exp: 3, size: 46),
              const SizedBox(width: 6),
              const Icon(Icons.arrow_forward_rounded, color: Colors.white),
              const SizedBox(width: 6),
              const TilePaint(exp: 4, size: 52, glow: true),
            ],
          ),
          const SizedBox(height: 12),
          step(Icons.swipe_rounded, 'Drag the top block of any column onto another column — or tap one column, then another.'),
          step(Icons.merge_rounded, 'Matching blocks that touch merge. Three at once make an even bigger block!'),
          step(Icons.bolt_rounded, 'Merges that cause more merges are combos and score extra.'),
          step(Icons.vertical_align_top_rounded, 'A new row rises every few moves. Don\'t let a column overflow!'),
          step(Icons.flag_rounded, 'Build the goal block to clear the level.'),
          const SizedBox(height: 16),
          PuffyButton(
            width: double.infinity,
            color: AppColors.good,
            shade: const Color(0xFF1E9E66),
            onTap: () => Navigator.pop(context),
            child: const Text('GOT IT'),
          ),
        ],
      ),
    );
  }
}
