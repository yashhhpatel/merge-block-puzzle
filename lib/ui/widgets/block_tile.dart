import 'package:flutter/material.dart';

import '../theme.dart';

/// A glossy numbered block. Pops when [pulse] changes and slides up from
/// below when [risen] is set on first build.
class BlockTile extends StatefulWidget {
  const BlockTile({
    super.key,
    required this.exp,
    required this.size,
    this.pulse = 0,
    this.risen = false,
    this.lifted = false,
    this.dim = false,
  });

  final int exp;
  final double size;
  final int pulse;
  final bool risen;
  final bool lifted;
  final bool dim;

  @override
  State<BlockTile> createState() => _BlockTileState();
}

class _BlockTileState extends State<BlockTile> with TickerProviderStateMixin {
  late final AnimationController _pop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
  );
  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    value: widget.risen ? 0 : 1,
  );

  static final _popScale = TweenSequence([
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.22).chain(CurveTween(curve: Curves.easeOut)), weight: 40),
    TweenSequenceItem(tween: Tween(begin: 1.22, end: 1.0).chain(CurveTween(curve: Curves.elasticOut)), weight: 60),
  ]);

  @override
  void initState() {
    super.initState();
    if (widget.risen) _enter.forward();
  }

  @override
  void didUpdateWidget(BlockTile old) {
    super.didUpdateWidget(old);
    if (widget.pulse != old.pulse) _pop.forward(from: 0);
  }

  @override
  void dispose() {
    _pop.dispose();
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_pop, _enter]),
      builder: (_, child) {
        final s = _pop.isAnimating ? _popScale.evaluate(_pop) : 1.0;
        final dy = (1 - Curves.easeOutCubic.transform(_enter.value)) * widget.size;
        return Transform.translate(
          offset: Offset(0, dy),
          child: Transform.scale(scale: s * (widget.lifted ? 1.08 : 1), child: child),
        );
      },
      child: TilePaint(exp: widget.exp, size: widget.size, glow: widget.lifted, dim: widget.dim),
    );
  }
}

/// The static look of a block, also used for previews and ghosts.
class TilePaint extends StatelessWidget {
  const TilePaint({super.key, required this.exp, required this.size, this.glow = false, this.dim = false});

  final int exp;
  final double size;
  final bool glow;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    final (light, dark) = tileColors(exp);
    final label = formatValue(exp);
    final fs = size * switch (label.length) { 1 || 2 => 0.44, 3 => 0.36, _ => 0.29 };
    final r = size * 0.2;
    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(r),
          color: dark,
          boxShadow: [
            if (glow) BoxShadow(color: light.withAlpha(200), blurRadius: 18, spreadRadius: 2),
            const BoxShadow(color: Color(0x55000000), offset: Offset(0, 3), blurRadius: 4),
          ],
        ),
        child: Padding(
          padding: EdgeInsets.only(bottom: size * 0.07),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(r),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [light, Color.lerp(light, dark, 0.55)!],
              ),
            ),
            child: Stack(
              children: [
                Positioned(
                  left: size * 0.1,
                  right: size * 0.1,
                  top: size * 0.06,
                  height: size * 0.3,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(r * 0.8),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.white.withAlpha(110), Colors.white.withAlpha(0)],
                      ),
                    ),
                  ),
                ),
                Center(
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: fs,
                      fontWeight: FontWeight.w900,
                      height: 1,
                      shadows: [Shadow(color: dark, offset: const Offset(0, 2), blurRadius: 1)],
                    ),
                  ),
                ),
                if (dim)
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0x66000000),
                        borderRadius: BorderRadius.circular(r),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
