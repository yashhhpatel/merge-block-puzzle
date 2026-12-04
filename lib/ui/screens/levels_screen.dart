import 'package:flutter/material.dart';

import '../../game/level_config.dart';
import '../../l10n/l10n.dart';
import '../../services/audio_service.dart';
import '../../services/storage.dart';
import '../theme.dart';
import '../widgets/block_tile.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';

/// Endless level map: every unlocked level plus a peek at upcoming ones.
class LevelsScreen extends StatelessWidget {
  const LevelsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Storage.instance;
    final unlocked = s.unlockedLevel;
    final count = ((unlocked + 9) ~/ 3 + 1) * 3;
    return Scaffold(
      body: GameBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const BackButtonIcon(),
                      color: Colors.white,
                      iconSize: 28,
                    ),
                    Text(tr('levels'),
                        style: const TextStyle(color: Colors.white, fontSize: 26, fontFamily: AppFonts.display, fontWeight: FontWeight.w700)),
                    const Spacer(),
                    StatPill(icon: Icons.star_rounded, label: '${s.totalStars}'),
                  ],
                ),
              ),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 14,
                    childAspectRatio: 0.82,
                  ),
                  itemCount: count,
                  itemBuilder: (_, i) => Entrance(
                    delay: Duration(milliseconds: 30 * (i % 15)),
                    child: _LevelCard(level: i + 1, unlocked: i + 1 <= unlocked),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LevelCard extends StatelessWidget {
  const _LevelCard({required this.level, required this.unlocked});
  final int level;
  final bool unlocked;

  @override
  Widget build(BuildContext context) {
    final cfg = LevelConfig.forLevel(level);
    final stars = Storage.instance.starsFor(level);
    final current = level == Storage.instance.unlockedLevel;
    return GestureDetector(
      onTap: unlocked
          ? () {
              AudioService.instance.play(Sfx.tap, volume: 0.5);
              Navigator.pop(context, level);
            }
          : null,
      child: Container(
        decoration: BoxDecoration(
          color: unlocked ? const Color(0x55000000) : const Color(0x33000000),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: current ? AppColors.accent : AppColors.panelBorder,
            width: current ? 2.5 : 1.2,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('$level',
                style: TextStyle(
                  color: unlocked ? Colors.white : Colors.white38,
                  fontSize: 26,
                  fontFamily: AppFonts.display, fontWeight: FontWeight.w700,
                )),
            const SizedBox(height: 6),
            unlocked
                ? (cfg.isPuzzle
                    ? const Icon(Icons.extension_rounded, color: Color(0xFFFF7AD9), size: 40)
                    : cfg.isBoss
                        ? const Text('👾', style: TextStyle(fontSize: 32))
                        : TilePaint(exp: cfg.goalExp, size: 40))
                : const Icon(Icons.lock_rounded, color: Colors.white38, size: 36),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < 3; i++)
                  Icon(Icons.star_rounded, size: 20, color: i < stars ? AppColors.accent : Colors.white24),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
