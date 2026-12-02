import 'dart:math';

import 'package:flutter/material.dart';

import '../theme.dart';

/// Fades, lifts and scales its child in after [delay].
class Entrance extends StatefulWidget {
  const Entrance({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.offset = const Offset(0, 24),
    this.duration = const Duration(milliseconds: 520),
  });

  final Widget child;
  final Duration delay;
  final Offset offset;
  final Duration duration;

  @override
  State<Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<Entrance> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duration);
  late final Animation<double> _a = CurvedAnimation(parent: _c, curve: Curves.easeOutBack);

  @override
  void initState() {
    super.initState();
    Future.delayed(widget.delay, () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _a,
      builder: (_, child) {
        final v = _a.value;
        return Opacity(
          opacity: _c.value.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: widget.offset * (1 - v),
            child: Transform.scale(scale: 0.92 + 0.08 * v, child: child),
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// A diagonal light sweep across the child every few seconds.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child, this.radius = 18, this.period = const Duration(seconds: 3)});
  final Widget child;
  final double radius;
  final Duration period;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.period)..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(widget.radius),
              child: AnimatedBuilder(
                animation: _c,
                builder: (_, _) {
                  // Sweep during the first 35% of the cycle, rest otherwise.
                  final t = (_c.value / 0.35).clamp(0.0, 1.0);
                  if (t >= 1) return const SizedBox.shrink();
                  return FractionalTranslation(
                    translation: Offset(-1.2 + 2.4 * t, 0),
                    child: Transform.rotate(
                      angle: 0.35,
                      child: Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: [
                            Colors.white.withAlpha(0),
                            Colors.white.withAlpha(90),
                            Colors.white.withAlpha(0),
                          ], stops: const [0.35, 0.5, 0.65]),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Gentle breathing scale, used to draw the eye to calls to action.
class Pulse extends StatefulWidget {
  const Pulse({super.key, required this.child, this.amount = 0.06, this.enabled = true});
  final Widget child;
  final double amount;
  final bool enabled;

  @override
  State<Pulse> createState() => _PulseState();
}

class _PulseState extends State<Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    // Created eagerly: a lazily-created controller first touched in
    // dispose() would look up a deactivated ancestor.
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))
      ..repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return ScaleTransition(
      scale: Tween(begin: 1.0, end: 1 + widget.amount)
          .animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
      child: widget.child,
    );
  }
}

/// Shakes its child whenever [tick] changes.
class Shake extends StatefulWidget {
  const Shake({super.key, required this.tick, required this.child, this.strength = 7});
  final int tick;
  final Widget child;
  final double strength;

  @override
  State<Shake> createState() => _ShakeState();
}

class _ShakeState extends State<Shake> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 380));

  @override
  void didUpdateWidget(Shake old) {
    super.didUpdateWidget(old);
    if (old.tick != widget.tick) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) {
        final t = _c.value;
        final damp = 1 - t;
        final dx = sin(t * pi * 9) * widget.strength * damp;
        final dy = cos(t * pi * 7) * widget.strength * 0.4 * damp;
        return Transform.translate(offset: Offset(dx, dy), child: child);
      },
      child: widget.child,
    );
  }
}

/// One-shot radial burst of sparks + a shock ring.
class ParticleBurst extends StatelessWidget {
  const ParticleBurst({super.key, required this.color, required this.size, this.seed = 0, this.count = 12});
  final Color color;
  final double size;
  final int seed;
  final int count;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 520),
        builder: (_, t, _) => CustomPaint(
          size: Size.square(size),
          painter: _BurstPainter(t, color, seed, count),
        ),
      ),
    );
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.t, this.color, this.seed, this.count);
  final double t;
  final Color color;
  final int seed;
  final int count;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final rng = Random(seed);
    final ease = Curves.easeOutCubic.transform(t);
    final fade = (1 - t).clamp(0.0, 1.0);

    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.06 * fade
      ..color = Colors.white.withAlpha((180 * fade).round());
    canvas.drawCircle(c, size.width * (0.3 + 0.45 * ease), ring);

    final p = Paint();
    for (var i = 0; i < count; i++) {
      final a = 2 * pi * i / count + rng.nextDouble() * 0.5;
      final dist = size.width * (0.25 + (0.55 + rng.nextDouble() * 0.35) * ease);
      final r = size.width * (0.035 + rng.nextDouble() * 0.04) * fade;
      p.color = (i.isEven ? color : Colors.white).withAlpha((255 * fade).round());
      canvas.drawCircle(c + Offset(cos(a), sin(a)) * dist, r, p);
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.t != t;
}

/// Full-screen confetti that keeps falling while mounted.
class Confetti extends StatefulWidget {
  const Confetti({super.key, this.count = 90, this.burst = true});
  final int count;
  final bool burst;

  @override
  State<Confetti> createState() => _ConfettiState();
}

class _Piece {
  _Piece(Random r, bool burst)
      : x = burst ? 0.5 + (r.nextDouble() - 0.5) * 0.2 : r.nextDouble(),
        y = burst ? 0.35 : -r.nextDouble() * 0.6,
        vx = burst ? (r.nextDouble() - 0.5) * 1.4 : (r.nextDouble() - 0.5) * 0.1,
        vy = burst ? -0.6 - r.nextDouble() * 0.9 : 0.1 + r.nextDouble() * 0.15,
        spin = (r.nextDouble() - 0.5) * 12,
        angle = r.nextDouble() * pi,
        w = 6 + r.nextDouble() * 6,
        h = 10 + r.nextDouble() * 8,
        color = _colors[r.nextInt(_colors.length)];

  static const _colors = [
    Color(0xFFFFC94A),
    Color(0xFFFF7AD9),
    Color(0xFF6FC3FF),
    Color(0xFF3DDC97),
    Color(0xFFB794FF),
    Color(0xFFFF6B6B),
  ];

  double x, y, vx, vy, spin, angle;
  final double w, h;
  final Color color;
}

class _ConfettiState extends State<Confetti> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(days: 1))..forward();
  final _rng = Random();
  late final List<_Piece> _pieces = List.generate(widget.count, (_) => _Piece(_rng, widget.burst));
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _c.addListener(_step);
  }

  void _step() {
    final now = _c.lastElapsedDuration ?? Duration.zero;
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = now;
    for (final p in _pieces) {
      p.vy += 0.9 * dt;
      p.vx *= 1 - 0.8 * dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt * 0.6;
      p.angle += p.spin * dt;
      if (p.y > 1.1) {
        p
          ..y = -0.05
          ..x = _rng.nextDouble()
          ..vy = 0.1 + _rng.nextDouble() * 0.15
          ..vx = (_rng.nextDouble() - 0.5) * 0.1;
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _ConfettiPainter(_pieces, _c),
        ),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.pieces, Listenable repaint) : super(repaint: repaint);
  final List<_Piece> pieces;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint();
    for (final c in pieces) {
      canvas.save();
      canvas.translate(c.x * size.width, c.y * size.height);
      canvas.rotate(c.angle);
      p.color = c.color;
      // Fake 3D flip by squashing width with the angle.
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: c.w * cos(c.angle * 1.7).abs() + 1, height: c.h),
          const Radius.circular(2),
        ),
        p,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => false;
}

/// Rotating rays behind trophies and rewards.
class SunRays extends StatefulWidget {
  const SunRays({super.key, required this.size, this.color = AppColors.accent});
  final double size;
  final Color color;

  @override
  State<SunRays> createState() => _SunRaysState();
}

class _SunRaysState extends State<SunRays> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 14))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RotationTransition(
        turns: _c,
        child: CustomPaint(size: Size.square(widget.size), painter: _RaysPainter(widget.color)),
      ),
    );
  }
}

class _RaysPainter extends CustomPainter {
  _RaysPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final paint = Paint()
      ..shader = RadialGradient(colors: [color.withAlpha(140), color.withAlpha(0)])
          .createShader(Rect.fromCircle(center: c, radius: r));
    const n = 14;
    for (var i = 0; i < n; i++) {
      final a = 2 * pi * i / n;
      final path = Path()
        ..moveTo(c.dx, c.dy)
        ..lineTo(c.dx + cos(a - 0.09) * r, c.dy + sin(a - 0.09) * r)
        ..lineTo(c.dx + cos(a + 0.09) * r, c.dy + sin(a + 0.09) * r)
        ..close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_RaysPainter old) => old.color != color;
}

/// Counts up to [value] with an ease-out.
class CountUp extends StatelessWidget {
  const CountUp({super.key, required this.value, required this.style, this.prefix = '', this.duration = const Duration(milliseconds: 1100)});
  final int value;
  final TextStyle style;
  final String prefix;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<int>(
      tween: IntTween(begin: 0, end: value),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => Text('$prefix${formatScore(v)}', style: style),
    );
  }
}

/// Shared page transition: fade + slight zoom.
Route<T> fadeRoute<T>(Widget page) => PageRouteBuilder<T>(
      transitionDuration: const Duration(milliseconds: 380),
      reverseTransitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (_, _, _) => page,
      transitionsBuilder: (_, a, _, child) {
        final curved = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(scale: Tween(begin: 1.05, end: 1.0).animate(curved), child: child),
        );
      },
    );

/// Slide-in-from-right transition for settings sub-pages.
Route<T> slideRoute<T>(Widget page) => PageRouteBuilder<T>(
      transitionDuration: const Duration(milliseconds: 340),
      reverseTransitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (_, _, _) => page,
      transitionsBuilder: (context, a, _, child) {
        final curved = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
        final dir = Directionality.of(context) == TextDirection.rtl ? -1.0 : 1.0;
        return SlideTransition(
          position: Tween(begin: Offset(0.25 * dir, 0), end: Offset.zero).animate(curved),
          child: FadeTransition(opacity: curved, child: child),
        );
      },
    );
