import 'package:flutter/material.dart';

import '../../config.dart';
import '../../game/game_controller.dart';
import '../../l10n/l10n.dart';
import '../../services/ads_service.dart';
import '../../services/audio_service.dart';
import '../../services/storage.dart';
import '../theme.dart';
import '../widgets/block_tile.dart';
import '../widgets/board_view.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/fx.dart';
import 'celebration_screen.dart';
import 'settings_screen.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.controller});
  final GameController controller;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with WidgetsBindingObserver {
  late GameController g = widget.controller;
  GamePhase _shownPhase = GamePhase.playing;
  bool _confetti = false;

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
      _confetti = false;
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
      _onWin();
    } else if (g.phase == GamePhase.gameOver) {
      Future.delayed(const Duration(milliseconds: 500), () {
        if (!mounted) return;
        showPopDialog(
          context,
          GameOverDialog(
            game: g,
            onRevive: g.revive,
            onRestart: _restart,
            onHome: () => Navigator.pop(context),
          ),
          dismissible: false,
        );
      });
    }
  }

  /// Win flow: let the final merge land → interstitial (test) → winning
  /// screen. Daily challenges go to the celebration + reward screen.
  Future<void> _onWin() async {
    await Future.delayed(const Duration(milliseconds: 750));
    if (!mounted) return;
    await AdsService.instance.showInterstitial();
    if (!mounted) return;
    if (g.isDaily) {
      final game = g;
      g.removeListener(_onChange);
      await Navigator.of(context).pushReplacement(fadeRoute(CelebrationScreen(game: game)));
      return;
    }
    setState(() => _confetti = true);
    await showPopDialog(context, LevelCompleteDialog(game: g, onNext: _nextLevel), dismissible: false);
  }

  void _nextLevel() => _swap(GameController.start(g.level + 1, score: g.score));
  void _restart() => _swap(g.isDaily ? GameController.daily(g.dailyDate!) : GameController.start(g.level));

  void _pause() {
    showPopDialog(
      context,
      PauseDialog(
        onRestart: _restart,
        onHome: () => Navigator.pop(context),
        onSettings: () async {
          await Navigator.of(context).push(slideRoute(const SettingsScreen()));
          if (mounted) setState(() {});
        },
      ),
    );
  }

  Future<void> _offerBooster(Booster b) async {
    final earned = await showPopDialog<bool>(context, BoosterAdDialog(booster: b));
    if (earned != true || !mounted) return;
    g.addBoosters(b, AppConfig.boostersPerAd);
    AudioService.instance.play(Sfx.coin);
    AudioService.instance.haptic();
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: Text(tr('added', {'n': AppConfig.boostersPerAd, 'name': tr(b.name)})),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ));
  }

  void _onUndo() {
    if (!g.undo()) _offerBooster(Booster.undo);
  }

  void _onSmash() {
    if (!g.toggleHammer()) _offerBooster(Booster.smash);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GameBackground(
        child: Stack(
          children: [
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Column(
                  children: [
                    const SizedBox(height: 8),
                    Entrance(offset: const Offset(0, -16), child: _topBar()),
                    const SizedBox(height: 12),
                    Entrance(delay: const Duration(milliseconds: 80), child: _scoreAndGoal()),
                    const SizedBox(height: 12),
                    Expanded(child: _boardPanel()),
                    const SizedBox(height: 10),
                    _nextRow(),
                    const SizedBox(height: 12),
                    Entrance(
                      delay: const Duration(milliseconds: 160),
                      offset: const Offset(0, 30),
                      child: _boosters(),
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
            if (_confetti) const Positioned.fill(child: Confetti()),
          ],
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
        if (g.isDaily)
          StatPill(
            icon: Icons.calendar_month_rounded,
            iconColor: const Color(0xFFFF7AD9),
            label: MaterialLocalizations.of(context).formatShortMonthDay(g.dailyDate!),
          )
        else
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
              Text(
                (g.isDaily ? tr('dailyChallenge') : '${tr('level')} ${g.level}').toUpperCase(),
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: AppColors.accent, fontWeight: FontWeight.w900, fontSize: 15, letterSpacing: 1.2),
              ),
              TweenAnimationBuilder<int>(
                tween: IntTween(end: g.score),
                duration: const Duration(milliseconds: 400),
                builder: (_, v, _) => Text(
                  formatScore(v),
                  style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w900, height: 1.1),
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
                  Text(tr('goal').toUpperCase(),
                      style: const TextStyle(
                          color: AppColors.textDim, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
                  const SizedBox(height: 6),
                  SizedBox(
                    width: 70,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(end: g.goalProgress),
                        duration: const Duration(milliseconds: 500),
                        curve: Curves.easeOutCubic,
                        builder: (_, v, _) => LinearProgressIndicator(
                          value: v,
                          minHeight: 8,
                          backgroundColor: Colors.white12,
                          color: Color.lerp(AppColors.accent, AppColors.good, v),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 10),
              Pulse(
                enabled: g.goalProgress >= 0.85,
                amount: 0.08,
                child: TilePaint(exp: g.config.goalExp, size: 50, glow: g.goalProgress >= 0.85),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _boardPanel() {
    return Shake(
      tick: g.shakeTick,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: const Color(0x2A000000),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: g.hammerMode ? AppColors.danger : AppColors.panelBorder,
            width: g.hammerMode ? 2.5 : 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: g.hammerMode ? AppColors.danger.withAlpha(90) : const Color(0x40000000),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned.fill(child: BoardView(game: g)),
            if (g.hammerMode)
              Positioned(
                left: 0,
                right: 0,
                top: 6,
                child: IgnorePointer(child: Center(child: _Banner(text: tr('tapToSmash')))),
              ),
          ],
        ),
      ),
    );
  }

  Widget _nextRow() {
    return Row(
      children: [
        Text(tr('next').toUpperCase(),
            style: const TextStyle(color: AppColors.textDim, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
        const SizedBox(width: 10),
        for (var i = 0; i < g.nextRow.length; i++)
          Padding(
            padding: const EdgeInsets.only(right: 5),
            child: AnimatedSwitcher(
              duration: Duration(milliseconds: 250 + i * 40),
              transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
              child: Opacity(
                key: ValueKey('${g.nextRow[i]}-$i-${g.moves ~/ g.config.riseEvery}'),
                opacity: 0.85,
                child: TilePaint(exp: g.nextRow[i], size: 28),
              ),
            ),
          ),
        const Spacer(),
        for (var i = 0; i < g.config.riseEvery; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutBack,
            margin: const EdgeInsets.only(left: 5),
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < g.movesUntilRise
                  ? (g.movesUntilRise == 1 ? AppColors.danger : AppColors.accent)
                  : Colors.white24,
              boxShadow: i < g.movesUntilRise && g.movesUntilRise == 1
                  ? const [BoxShadow(color: AppColors.danger, blurRadius: 8)]
                  : null,
            ),
          ),
      ],
    );
  }

  Widget _boosters() {
    final playing = g.phase == GamePhase.playing && !g.busy;
    return Row(
      children: [
        Expanded(
          child: _BoosterButton(
            icon: Icons.undo_rounded,
            label: tr('undo'),
            count: g.boosterCount(Booster.undo),
            onTap: playing && (g.hasUndoStep || g.boosterCount(Booster.undo) == 0) ? _onUndo : null,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _BoosterButton(
            icon: Icons.gavel_rounded,
            label: g.hammerMode ? tr('cancel') : tr('smash'),
            count: g.boosterCount(Booster.smash),
            active: g.hammerMode,
            onTap: playing ? _onSmash : null,
          ),
        ),
      ],
    );
  }
}

/// Booster button with a count badge; at zero the badge becomes a pulsing
/// "free with a video" hint (never blocks play).
class _BoosterButton extends StatelessWidget {
  const _BoosterButton({
    required this.icon,
    required this.label,
    required this.count,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final int count;
  final VoidCallback? onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final empty = count <= 0;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        PuffyButton(
          height: 56,
          color: active ? AppColors.danger : const Color(0xFF6B5BD6),
          shade: active ? const Color(0xFFB8304C) : const Color(0xFF41349A),
          onTap: onTap,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 28),
              const SizedBox(width: 8),
              Flexible(child: Text(label, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17))),
            ],
          ),
        ),
        PositionedDirectional(
          top: -8,
          end: -4,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
            child: empty
                ? Pulse(
                    key: const ValueKey('ad'),
                    amount: 0.12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.good,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.smart_display_rounded, size: 15, color: Colors.white),
                          Text(' +${AppConfig.boostersPerAd}',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 12)),
                        ],
                      ),
                    ),
                  )
                : Container(
                    key: ValueKey(count),
                    constraints: const BoxConstraints(minWidth: 26),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: Text('$count',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Color(0xFF5A3A00), fontWeight: FontWeight.w900, fontSize: 13)),
                  ),
          ),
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
