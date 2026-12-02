import 'package:flutter/material.dart';

import '../../config.dart';
import '../../game/game_controller.dart';
import '../../game/level_config.dart';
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
    WidgetsBinding.instance.addPostFrameCallback((_) => _introduceMechanics());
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
    if (state == AppLifecycleState.paused) {
      g.saveNow();
      g.paused = true;
    } else if (state == AppLifecycleState.resumed && !_dialogOpen) {
      g.paused = false;
    }
  }

  bool _dialogOpen = false;

  /// Shows a dialog with the Time Attack clock paused.
  Future<T?> _dialog<T>(Widget child, {bool dismissible = true}) async {
    _dialogOpen = true;
    g.paused = true;
    final r = await showPopDialog<T>(context, child, dismissible: dismissible);
    _dialogOpen = false;
    g.paused = false;
    return r;
  }

  /// First time a level contains a new kind of block, explain it.
  Future<void> _introduceMechanics() async {
    for (final m in g.config.mechanics) {
      if (!mounted) return;
      if (Storage.instance.seenMechanic(m.name)) continue;
      Storage.instance.markMechanicSeen(m.name);
      AudioService.instance.play(Sfx.star, volume: 0.6);
      await _dialog(MechanicIntroDialog(mechanic: m));
    }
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      old.dispose();
      _introduceMechanics();
    });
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
        if (g.isScoreMode) setState(() => _confetti = g.newBest || g.timeUp);
        _dialog(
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
    await _dialog(LevelCompleteDialog(game: g, onNext: _nextLevel), dismissible: false);
  }

  void _nextLevel() => _swap(GameController.start(g.level + 1, score: g.score));

  void _restart() => _swap(switch (g.mode) {
        GameMode.daily => GameController.daily(g.dailyDate!),
        GameMode.endless => GameController.endless(),
        GameMode.timeAttack => GameController.timeAttack(),
        GameMode.level => GameController.start(g.level),
      });

  void _pause() {
    _dialog(
      PauseDialog(
        onRestart: _restart,
        onHome: () => Navigator.pop(context),
        onSettings: () async {
          g.paused = true;
          await Navigator.of(context).push(slideRoute(const SettingsScreen()));
          g.paused = false;
          if (mounted) setState(() {});
        },
      ),
    );
  }

  Future<void> _offerBooster(Booster b) async {
    final earned = await _dialog<bool>(BoosterAdDialog(booster: b));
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
    final pill = switch (g.mode) {
      GameMode.daily => StatPill(
          icon: Icons.calendar_month_rounded,
          iconColor: const Color(0xFFFF7AD9),
          label: MaterialLocalizations.of(context).formatShortMonthDay(g.dailyDate!),
        ),
      _ => StatPill(icon: Icons.emoji_events_rounded, label: formatScore(g.best)),
    };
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
        pill,
        const Spacer(),
        StatPill(icon: Icons.monetization_on_rounded, label: '${g.coins}'),
      ],
    );
  }

  String get _title => switch (g.mode) {
        GameMode.daily => tr('dailyChallenge'),
        GameMode.endless => tr('endless'),
        GameMode.timeAttack => tr('timeAttack'),
        GameMode.level => '${tr('level')} ${g.level}',
      };

  Widget _scoreAndGoal() {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      _title.toUpperCase(),
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: AppColors.accent, fontWeight: FontWeight.w900, fontSize: 15, letterSpacing: 1.2),
                    ),
                  ),
                  if (g.config.gravityFlip) ...[
                    const SizedBox(width: 6),
                    const Icon(Icons.vertical_align_bottom_rounded, color: Color(0xFF6FC3FF), size: 18),
                  ],
                ],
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
        _goalBox(),
      ],
    );
  }

  Widget _goalBox() {
    final Widget label;
    final double progress;
    final Color barColor;
    final Widget icon;
    switch (g.mode) {
      case GameMode.timeAttack:
        final secs = g.timeLeft.ceil();
        label = Text('${secs ~/ 60}:${(secs % 60).toString().padLeft(2, '0')}',
            style: TextStyle(
              color: secs <= 10 ? AppColors.danger : Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: 18,
            ));
        progress = (g.timeLeft / g.config.timeLimit).clamp(0.0, 1.0);
        barColor = Color.lerp(AppColors.danger, AppColors.good, progress)!;
        icon = Pulse(
          enabled: secs <= 10,
          amount: 0.12,
          child: const Icon(Icons.timer_rounded, color: AppColors.accent, size: 46),
        );
      case GameMode.endless:
        label = Text(tr('best').toUpperCase(),
            style: const TextStyle(color: AppColors.textDim, fontWeight: FontWeight.w900, letterSpacing: 1.5));
        progress = g.best == 0 ? 0 : (g.score / g.best).clamp(0.0, 1.0);
        barColor = AppColors.accent;
        icon = const Icon(Icons.all_inclusive_rounded, color: Color(0xFF6FC3FF), size: 46);
      case GameMode.level || GameMode.daily:
        label = Text((g.config.isBoss ? 'BOSS' : tr('goal')).toUpperCase(),
            style: const TextStyle(color: AppColors.textDim, fontWeight: FontWeight.w900, letterSpacing: 1.5));
        progress = g.goalProgress;
        barColor = g.config.isBoss
            ? Color.lerp(AppColors.danger, AppColors.good, progress)!
            : Color.lerp(AppColors.accent, AppColors.good, progress)!;
        icon = g.config.isBoss
            ? const Text('👾', style: TextStyle(fontSize: 38))
            : Pulse(
                enabled: progress >= 0.85,
                amount: 0.08,
                child: TilePaint(exp: g.config.goalExp, size: 50, glow: progress >= 0.85),
              );
    }
    return Container(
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
              label,
              const SizedBox(height: 6),
              SizedBox(
                width: 70,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: progress),
                    duration: const Duration(milliseconds: 400),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, _) => LinearProgressIndicator(
                      value: v,
                      minHeight: 8,
                      backgroundColor: Colors.white12,
                      color: barColor,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 10),
          SizedBox(width: 50, height: 50, child: Center(child: icon)),
        ],
      ),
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
        if (g.config.gravityFlip)
          const Icon(Icons.arrow_downward_rounded, color: AppColors.textDim, size: 18),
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
                key: ValueKey('${g.nextRow[i].exp}-$i-${g.moves ~/ g.config.riseEvery}'),
                opacity: 0.85,
                child: TilePaint(
                  exp: g.nextRow[i].exp,
                  size: 28,
                  ice: g.nextRow[i].ice,
                  bomb: g.nextRow[i].bomb,
                  wild: g.nextRow[i].wild,
                ),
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
