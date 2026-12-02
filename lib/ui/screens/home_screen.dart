import 'dart:math';

import 'package:flutter/material.dart';

import '../../game/game_controller.dart';
import '../../services/storage.dart';
import '../theme.dart';
import '../widgets/block_tile.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import 'game_screen.dart';
import 'levels_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _bob =
      AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat();

  Storage get s => Storage.instance;

  @override
  void dispose() {
    _bob.dispose();
    super.dispose();
  }

  Future<void> _open(GameController c) async {
    await Navigator.of(context).push(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 350),
      pageBuilder: (_, _, _) => GameScreen(controller: c),
      transitionsBuilder: (_, a, _, child) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween(begin: 1.06, end: 1.0).animate(a), child: child),
      ),
    ));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final saved = GameController.fromSave(s.savedGame);
    return Scaffold(
      body: GameBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              children: [
                const SizedBox(height: 12),
                Row(
                  children: [
                    StatPill(icon: Icons.emoji_events_rounded, label: formatScore(s.bestScore)),
                    const Spacer(),
                    StatPill(icon: Icons.monetization_on_rounded, label: '${s.coins}'),
                  ],
                ),
                const Spacer(),
                _logo(),
                const SizedBox(height: 14),
                const Text(
                  'MERGE\nBLOCK PUZZLE',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 40,
                    height: 1.0,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.5,
                    shadows: [Shadow(color: Color(0xFF6A4FE8), offset: Offset(0, 5))],
                  ),
                ),
                const Spacer(),
                if (saved != null) ...[
                  PuffyButton(
                    width: double.infinity,
                    height: 64,
                    color: AppColors.good,
                    shade: const Color(0xFF1E9E66),
                    onTap: () => _open(saved),
                    child: Text('CONTINUE  •  LV ${saved.level}', style: const TextStyle(fontSize: 22)),
                  ),
                  const SizedBox(height: 14),
                ],
                PuffyButton(
                  width: double.infinity,
                  height: 64,
                  onTap: () => _open(GameController.start(s.unlockedLevel)),
                  child: Text(
                    saved != null ? 'NEW GAME  •  LV ${s.unlockedLevel}' : 'PLAY  •  LV ${s.unlockedLevel}',
                    style: const TextStyle(fontSize: 22),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: PuffyButton(
                        color: const Color(0xFF6FA8FF),
                        shade: const Color(0xFF3A6FD0),
                        onTap: () async {
                          final lvl = await Navigator.of(context)
                              .push<int>(MaterialPageRoute(builder: (_) => const LevelsScreen()));
                          if (lvl != null && mounted) _open(GameController.start(lvl));
                        },
                        child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Icon(Icons.grid_view_rounded),
                          SizedBox(width: 8),
                          Text('LEVELS'),
                        ]),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: PuffyButton(
                        color: const Color(0xFFB07CFF),
                        shade: const Color(0xFF7A4BD6),
                        onTap: () => _showStats(),
                        child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Icon(Icons.bar_chart_rounded),
                          SizedBox(width: 8),
                          Text('STATS'),
                        ]),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  alignment: WrapAlignment.center,
                  children: [
                    TextButton.icon(
                      onPressed: () => showPopDialog(context, const HowToPlayDialog()),
                      icon: const Icon(Icons.help_outline_rounded, color: AppColors.textDim),
                      label: const Text('How to play',
                          style: TextStyle(color: AppColors.textDim, fontWeight: FontWeight.w700)),
                    ),
                    TextButton.icon(
                      onPressed: () => showPopDialog(
                        context,
                        const SettingsDialog(),
                      ),
                      icon: const Icon(Icons.settings_rounded, color: AppColors.textDim),
                      label: const Text('Settings',
                          style: TextStyle(color: AppColors.textDim, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _logo() {
    const exps = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11];
    return SizedBox(
      height: 150,
      child: AnimatedBuilder(
        animation: _bob,
        builder: (_, _) => Stack(
          alignment: Alignment.center,
          children: [
            for (var i = 0; i < 5; i++)
              Transform.translate(
                offset: Offset(
                  (i - 2) * 62.0,
                  sin(2 * pi * (_bob.value + i * 0.18)) * 10 + (i - 2).abs() * 14.0,
                ),
                child: Transform.rotate(
                  angle: (i - 2) * 0.12,
                  child: TilePaint(exp: exps[(i * 2 + 1) % exps.length], size: i == 2 ? 84 : 62),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showStats() {
    Widget row(String k, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Text(k, style: const TextStyle(color: AppColors.textDim, fontSize: 17, fontWeight: FontWeight.w700)),
            const Spacer(),
            Text(v, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
          ]),
        );
    showPopDialog(
      context,
      GlassCard(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('STATS', style: TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900)),
            const SizedBox(height: 12),
            row('Best score', formatScore(s.bestScore)),
            row('Highest block', s.highestTileExp == 0 ? '-' : formatValue(s.highestTileExp)),
            row('Levels cleared', '${s.unlockedLevel - 1}'),
            row('Stars', '${s.totalStars}'),
            row('Total merges', formatScore(s.totalMerges)),
            row('Games played', '${s.gamesPlayed}'),
            const SizedBox(height: 16),
            PuffyButton(
              width: double.infinity,
              color: AppColors.good,
              shade: const Color(0xFF1E9E66),
              onTap: () => Navigator.pop(context),
              child: const Text('CLOSE'),
            ),
          ],
        ),
      ),
    );
  }
}
