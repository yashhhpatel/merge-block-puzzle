import 'dart:math';

import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../services/audio_service.dart';
import '../../services/storage.dart';
import '../theme.dart';
import '../widgets/block_tile.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';
import 'home_screen.dart';

/// Four animated "how to play" pages. Shown before the home screen on the
/// first launch, and from Settings any time.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, this.replay = false});

  /// Opened from Settings: just pop when done.
  final bool replay;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> with SingleTickerProviderStateMixin {
  final _pages = PageController();
  late final AnimationController _loop;
  int _page = 0;

  static const _count = 4;

  @override
  void initState() {
    super.initState();
    _loop = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..repeat();
  }

  @override
  void dispose() {
    _pages.dispose();
    _loop.dispose();
    super.dispose();
  }

  void _finish() {
    Storage.instance.seenOnboarding = true;
    AudioService.instance.play(Sfx.whoosh, volume: 0.6);
    if (widget.replay) {
      Navigator.pop(context);
    } else {
      Navigator.of(context).pushReplacement(fadeRoute(const HomeScreen()));
    }
  }

  void _next() {
    AudioService.instance.play(Sfx.tap, volume: 0.5);
    if (_page == _count - 1) {
      _finish();
    } else {
      _pages.nextPage(duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    final last = _page == _count - 1;
    return Scaffold(
      body: GameBackground(
        child: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: AnimatedOpacity(
                  opacity: last ? 0 : 1,
                  duration: const Duration(milliseconds: 200),
                  child: TextButton(
                    onPressed: last ? null : _finish,
                    child: Text(tr('skip'),
                        style: const TextStyle(color: AppColors.textDim, fontWeight: FontWeight.w800, fontSize: 16)),
                  ),
                ),
              ),
              Expanded(
                child: PageView(
                  controller: _pages,
                  onPageChanged: (p) => setState(() => _page = p),
                  children: [
                    _buildPage(0, 'onb1t', 'onb1b', _DragDemo(_loop)),
                    _buildPage(1, 'onb2t', 'onb2b', _MergeDemo(_loop)),
                    _buildPage(2, 'onb3t', 'onb3b', _ComboDemo(_loop)),
                    _buildPage(3, 'onb4t', 'onb4b', _RiseDemo(_loop)),
                  ],
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _count; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutBack,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: i == _page ? 26 : 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: i == _page ? AppColors.accent : Colors.white24,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(28, 22, 28, 24),
                child: Shimmer(
                  child: PuffyButton(
                    width: double.infinity,
                    height: 60,
                    color: last ? AppColors.good : AppColors.accent,
                    shade: last ? AppColors.goodDark : AppColors.accentDark,
                    onTap: _next,
                    child: Text((last ? tr('letsPlay') : tr('nextPage')).toUpperCase(),
                        style: const TextStyle(fontSize: 21)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPage(int index, String title, String body, Widget demo) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        children: [
          const Spacer(),
          SizedBox(
            height: 260,
            child: Stack(
              alignment: Alignment.center,
              children: [const SunRays(size: 300, color: Color(0xFFFFD36B)), demo],
            ),
          ),
          const SizedBox(height: 26),
          Text(
            tr(title),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 30,
              fontFamily: AppFonts.display, fontWeight: FontWeight.w700,
              shadows: [Shadow(color: AppColors.textShadow, offset: Offset(0, 4))],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            tr(body),
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textDim, fontSize: 17, height: 1.4, fontWeight: FontWeight.w600),
          ),
          const Spacer(),
        ],
      ),
    );
  }
}

/// Mini board frame for the demos.
class _Frame extends StatelessWidget {
  const _Frame({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        width: 210,
        height: 210,
        decoration: BoxDecoration(
          color: const Color(0x33000000),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppColors.panelBorder, width: 1.5),
        ),
        child: child,
      );
}

const _s = 56.0;

class _DragDemo extends AnimatedWidget {
  const _DragDemo(Animation<double> a) : super(listenable: a);

  @override
  Widget build(BuildContext context) {
    final t = (listenable as Animation<double>).value;
    final k = Curves.easeInOutCubic.transform(((t - 0.15) / 0.55).clamp(0.0, 1.0));
    final from = const Offset(20, 74);
    final to = const Offset(134, 130);
    final lift = sin(k * pi) * 40;
    final pos = Offset.lerp(from, to, k)! - Offset(0, lift);
    return _Frame(
      child: Stack(
        children: [
          const Positioned(left: 20, top: 130, child: TilePaint(exp: 2, size: _s)),
          Positioned(left: pos.dx, top: pos.dy, child: TilePaint(exp: 4, size: _s, glow: k > 0 && k < 1)),
          Positioned(
            left: pos.dx + _s * 0.55,
            top: pos.dy + _s * 0.55,
            child: Opacity(
              opacity: k < 1 ? 1 : 0,
              child: const Icon(Icons.touch_app_rounded, color: Colors.white, size: 40, shadows: [
                Shadow(color: Color(0x88000000), blurRadius: 6),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _MergeDemo extends AnimatedWidget {
  const _MergeDemo(Animation<double> a) : super(listenable: a);

  @override
  Widget build(BuildContext context) {
    final t = (listenable as Animation<double>).value;
    final k = Curves.easeInCubic.transform((t / 0.45).clamp(0.0, 1.0));
    final merged = t > 0.45;
    final pop = merged ? Curves.elasticOut.transform(((t - 0.45) / 0.35).clamp(0.0, 1.0)) : 0.0;
    return _Frame(
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (!merged) ...[
            Transform.translate(offset: Offset(-60 + 60 * k, 0), child: const TilePaint(exp: 3, size: _s)),
            Transform.translate(offset: Offset(60 - 60 * k, 0), child: const TilePaint(exp: 3, size: _s)),
          ] else ...[
            Transform.scale(scale: 0.6 + 0.5 * pop, child: const TilePaint(exp: 4, size: _s + 8, glow: true)),
            if (t < 0.8) ParticleBurst(key: ValueKey(t > 0.45), color: tileColors(4).$1, size: 160),
          ],
        ],
      ),
    );
  }
}

class _ComboDemo extends AnimatedWidget {
  const _ComboDemo(Animation<double> a) : super(listenable: a);

  @override
  Widget build(BuildContext context) {
    final t = (listenable as Animation<double>).value;
    final stage = t < 0.3 ? 0 : (t < 0.6 ? 1 : 2);
    final words = stage == 2 ? Curves.elasticOut.transform(((t - 0.6) / 0.3).clamp(0.0, 1.0)) : 0.0;
    return _Frame(
      child: Stack(
        alignment: Alignment.center,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (stage == 0) const TilePaint(exp: 2, size: 50),
              if (stage <= 1) TilePaint(exp: stage == 0 ? 2 : 3, size: 50, glow: stage == 1),
              const SizedBox(height: 4),
              TilePaint(exp: stage == 2 ? 4 : 3, size: stage == 2 ? 60 : 50, glow: stage == 2),
            ],
          ),
          Positioned(
            top: 18,
            child: Transform.scale(
              scale: words,
              child: Text(tr('great'),
                  style: const TextStyle(
                    color: AppColors.accent,
                    fontSize: 34,
                    fontFamily: AppFonts.display, fontWeight: FontWeight.w700,
                    fontStyle: FontStyle.italic,
                    shadows: [Shadow(color: Color(0xAA3B1E0C), offset: Offset(0, 3))],
                  )),
            ),
          ),
        ],
      ),
    );
  }
}

class _RiseDemo extends AnimatedWidget {
  const _RiseDemo(Animation<double> a) : super(listenable: a);

  @override
  Widget build(BuildContext context) {
    final t = (listenable as Animation<double>).value;
    final k = Curves.easeOutCubic.transform(((t - 0.2) / 0.4).clamp(0.0, 1.0));
    const row1 = [1, 3, 2];
    const row2 = [4, 1, 5];
    Widget row(List<int> e) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [for (final x in e) Padding(padding: const EdgeInsets.all(3), child: TilePaint(exp: x, size: 50))],
        );
    return _Frame(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          alignment: Alignment.bottomCenter,
          children: [
            Positioned(bottom: 10 + 56 * k, child: row(row1)),
            Positioned(bottom: 10 - 56 + 56 * k, child: row(row2)),
            Positioned(
              top: 10,
              right: 12,
              child: Pulse(child: const TilePaint(exp: 8, size: 44, glow: true)),
            ),
          ],
        ),
      ),
    );
  }
}
