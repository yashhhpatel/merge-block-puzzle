import 'package:flutter/material.dart';

import '../../game/game_controller.dart';
import '../../services/storage.dart';
import '../theme.dart';
import '../widgets/block_tile.dart';
import '../widgets/board_view.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.controller});
  final GameController controller;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with WidgetsBindingObserver {
  late GameController g = widget.controller;
  GamePhase _shownPhase = GamePhase.playing;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    g.addListener(_onChange);
    if (!Storage.instance.seenTutorial) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Storage.instance.seenTutorial = true;
        showPopDialog(context, const HowToPlayDialog());
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    g.removeListener(_onChange);
    g.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) g.saveNow();
  }

  void _swap(GameController next) {
    g.removeListener(_onChange);
    final old = g;
    setState(() {
      g = next;
      _shownPhase = GamePhase.playing;
    });
    g.addListener(_onChange);
    g.saveNow();
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  void _onChange() {
    if (!mounted) return;
    setState(() {});
    if (g.phase == _shownPhase) return;
    _shownPhase = g.phase;
    if (g.phase == GamePhase.levelComplete) {
      Future.delayed(const Duration(milliseconds: 650), () {
        if (!mounted) return;
        showPopDialog(
          context,
          LevelCompleteDialog(game: g, onNext: _nextLevel),
          dismissible: false,
        );
      });
    } else if (g.phase == GamePhase.gameOver) {
      Future.delayed(const Duration(milliseconds: 500), () {
        if (!mounted) return;
        showPopDialog(
          context,
          GameOverDialog(
            game: g,
            onRevive: () {
              if (g.revive()) _shownPhase = GamePhase.playing;
            },
            onRestart: _restart,
            onHome: () => Navigator.pop(context),
          ),
          dismissible: false,
        );
      });
    }
  }

  void _nextLevel() => _swap(GameController.start(g.level + 1, score: g.score));
  void _restart() => _swap(GameController.start(g.level));

  void _pause() {
    showPopDialog(context, PauseDialog(onRestart: _restart, onHome: () => Navigator.pop(context)));
  }

  void _notEnoughCoins() {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(const SnackBar(
        content: Text('Not enough coins — clear levels to earn more!'),
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 2),
      ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GameBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Column(
              children: [
                const SizedBox(height: 8),
                _topBar(),
                const SizedBox(height: 12),
                _scoreAndGoal(),
                const SizedBox(height: 12),
                Expanded(child: _boardPanel()),
                const SizedBox(height: 10),
                _nextRow(),
                const SizedBox(height: 12),
                _boosters(),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _topBar() {
    return Row(
      children: [
        PuffyButton(
          width: 48,
          height: 44,
          radius: 14,
          color: const Color(0xFF6B5BD6),
          shade: const Color(0xFF41349A),
          onTap: _pause,
          child: const Icon(Icons.pause_rounded, size: 28),
        ),
        const SizedBox(width: 10),
        StatPill(icon: Icons.emoji_events_rounded, label: formatScore(g.best)),
        const Spacer(),
        StatPill(icon: Icons.monetization_on_rounded, label: '${g.coins}'),
      ],
    );
  }

  Widget _scoreAndGoal() {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('LEVEL ${g.level}',
                  style: const TextStyle(
                      color: AppColors.accent, fontWeight: FontWeight.w900, fontSize: 16, letterSpacing: 1.2)),
              TweenAnimationBuilder<int>(
                tween: IntTween(end: g.score),
                duration: const Duration(milliseconds: 400),
                builder: (_, v, _) => Text(
                  formatScore(v),
                  style: const TextStyle(color: Colors.white, fontSize: 38, fontWeight: FontWeight.w900, height: 1.1),
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          decoration: BoxDecoration(
            color: const Color(0x33000000),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.panelBorder),
          ),
          child: Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text('GOAL',
                      style: TextStyle(color: AppColors.textDim, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
                  const SizedBox(height: 6),
                  SizedBox(
                    width: 70,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(end: g.goalProgress),
                        duration: const Duration(milliseconds: 400),
                        builder: (_, v, _) => LinearProgressIndicator(
                          value: v,
                          minHeight: 8,
                          backgroundColor: Colors.white12,
                          color: AppColors.good,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 10),
              TilePaint(exp: g.config.goalExp, size: 50),
            ],
          ),
        ),
      ],
    );
  }

  Widget _boardPanel() {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0x2A000000),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.panelBorder, width: 1.5),
        boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 20, offset: Offset(0, 8))],
      ),
      child: Stack(
        children: [
          Positioned.fill(child: BoardView(game: g)),
          if (g.hammerMode)
            const Positioned(
              left: 0,
              right: 0,
              top: 6,
              child: IgnorePointer(
                child: Center(
                  child: _Banner(text: 'Tap a block to smash it'),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _nextRow() {
    return Row(
      children: [
        const Text('NEXT',
            style: TextStyle(color: AppColors.textDim, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
        const SizedBox(width: 10),
        for (final e in g.nextRow)
          Padding(
            padding: const EdgeInsets.only(right: 5),
            child: Opacity(opacity: 0.85, child: TilePaint(exp: e, size: 30)),
          ),
        const Spacer(),
        for (var i = 0; i < g.config.riseEvery; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            margin: const EdgeInsets.only(left: 5),
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < g.movesUntilRise
                  ? (g.movesUntilRise == 1 ? AppColors.danger : AppColors.accent)
                  : Colors.white24,
            ),
          ),
      ],
    );
  }

  Widget _boosters() {
    Widget booster(IconData icon, String label, int cost, VoidCallback? onTap, {bool active = false}) {
      return Expanded(
        child: PuffyButton(
          height: 58,
          color: active ? AppColors.danger : const Color(0xFF6B5BD6),
          shade: active ? const Color(0xFFB8304C) : const Color(0xFF41349A),
          onTap: onTap,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 28),
              const SizedBox(width: 8),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: const TextStyle(fontSize: 15)),
                  Row(children: [
                    const Icon(Icons.monetization_on_rounded, size: 14, color: AppColors.accent),
                    Text(' $cost', style: const TextStyle(fontSize: 13)),
                  ]),
                ],
              ),
            ],
          ),
        ),
      );
    }

    final playing = g.phase == GamePhase.playing && !g.busy;
    return Row(
      children: [
        booster(Icons.undo_rounded, 'Undo', GameController.undoCost, g.canUndo
            ? () {
                if (!g.undo()) _notEnoughCoins();
              }
            : null),
        const SizedBox(width: 12),
        booster(
          Icons.gavel_rounded,
          g.hammerMode ? 'Cancel' : 'Smash',
          GameController.hammerCost,
          playing
              ? () {
                  if (!g.hammerMode && g.coins < GameController.hammerCost) {
                    _notEnoughCoins();
                  } else {
                    g.toggleHammer();
                  }
                }
              : null,
          active: g.hammerMode,
        ),
      ],
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(color: AppColors.danger, borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
      );
}
