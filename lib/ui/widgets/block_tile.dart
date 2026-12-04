import 'dart:math';

import 'package:flutter/material.dart';

import '../../game/cosmetics.dart';
import '../../game/models.dart';
import '../theme.dart';

/// A board block. Pops when [Tile.pulse] changes and slides in according
/// to [Tile.enter] on first build.
class BlockTile extends StatefulWidget {
  const BlockTile({super.key, required this.tile, required this.size, this.lifted = false});

  final Tile tile;
  final double size;
  final bool lifted;

  @override
  State<BlockTile> createState() => _BlockTileState();
}

class _BlockTileState extends State<BlockTile> with TickerProviderStateMixin {
  late final AnimationController _pop;
  late final AnimationController _enter;
  late final Enter _enterFrom;
  late int _lastPulse;

  static final _popScale = TweenSequence([
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.22).chain(CurveTween(curve: Curves.easeOut)), weight: 40),
    TweenSequenceItem(tween: Tween(begin: 1.22, end: 1.0).chain(CurveTween(curve: Curves.elasticOut)), weight: 60),
  ]);

  @override
  void initState() {
    super.initState();
    _enterFrom = widget.tile.enter;
    _lastPulse = widget.tile.pulse;
    _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 300));
    _enter = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: _enterFrom == Enter.fromAbove ? 520 : 280),
      value: _enterFrom == Enter.none ? 1 : 0,
    );
    if (_enterFrom != Enter.none) _enter.forward();
  }

  @override
  void didUpdateWidget(BlockTile old) {
    super.didUpdateWidget(old);
    if (widget.tile.pulse != _lastPulse) {
      _lastPulse = widget.tile.pulse;
      _pop.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _pop.dispose();
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tile;
    return AnimatedBuilder(
      animation: Listenable.merge([_pop, _enter]),
      builder: (_, child) {
        final s = _pop.isAnimating ? _popScale.evaluate(_pop) : 1.0;
        final v = _enter.value;
        final dy = switch (_enterFrom) {
          Enter.fromBelow => (1 - Curves.easeOutCubic.transform(v)) * widget.size,
          Enter.fromAbove => -(1 - Curves.bounceOut.transform(v)) * widget.size * 3,
          Enter.none => 0.0,
        };
        return Transform.translate(
          offset: Offset(0, dy),
          child: Opacity(
            opacity: _enterFrom == Enter.fromAbove ? v.clamp(0.0, 1.0) : 1,
            child: Transform.scale(scale: s * (widget.lifted ? 1.08 : 1), child: child),
          ),
        );
      },
      child: TilePaint(
        exp: t.exp,
        size: widget.size,
        glow: widget.lifted,
        ice: t.ice,
        bomb: t.bomb,
        wild: t.wild,
        lockExp: t.lockExp,
        bossHp: t.bossHp,
        bossMaxHp: t.bossMaxHp,
      ),
    );
  }
}

/// The static look of a block, also used for previews, ghosts and the shop.
class TilePaint extends StatelessWidget {
  const TilePaint({
    super.key,
    required this.exp,
    required this.size,
    this.glow = false,
    this.dim = false,
    this.style,
    this.ice = 0,
    this.bomb = false,
    this.wild = false,
    this.lockExp = 0,
    this.bossHp = 0,
    this.bossMaxHp = 0,
  });

  final int exp;
  final double size;
  final bool glow;
  final bool dim;

  /// Overrides the equipped skin (shop previews).
  final SkinStyle? style;
  final int ice;
  final bool bomb;
  final bool wild;
  final int lockExp;
  final int bossHp;
  final int bossMaxHp;

  @override
  Widget build(BuildContext context) {
    if (bossHp > 0) return _BossPaint(size: size, hp: bossHp, maxHp: bossMaxHp);
    if (lockExp > 0) return _LockedPaint(size: size, lockExp: lockExp);

    final skin = style ?? Cosmetics.instance.skinStyle;
    Widget body = wild ? _WildPaint(size: size, skin: skin) : _SkinPaint(exp: exp, size: size, skin: skin, glow: glow);
    if (bomb) {
      body = Stack(clipBehavior: Clip.none, children: [
        body,
        Positioned(right: -size * 0.06, top: -size * 0.08, child: _BombBadge(size: size * 0.42)),
      ]);
    }
    if (ice > 0) {
      body = Stack(children: [body, Positioned.fill(child: _IceOverlay(size: size, cracked: ice == 1))]);
    }
    if (dim) {
      body = Stack(children: [
        body,
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(color: const Color(0x66000000), borderRadius: BorderRadius.circular(size * 0.2)),
          ),
        ),
      ]);
    }
    return SizedBox(width: size, height: size, child: body);
  }
}

String _label(int exp) => formatValue(exp);

double _fontSize(String label, double size) => size * switch (label.length) { 1 || 2 => 0.44, 3 => 0.36, _ => 0.29 };

class _SkinPaint extends StatelessWidget {
  const _SkinPaint({required this.exp, required this.size, required this.skin, required this.glow});
  final int exp;
  final double size;
  final SkinStyle skin;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    var (light, dark) = tileColors(exp);
    final label = _label(exp);
    final fs = _fontSize(label, size);

    switch (skin) {
      case SkinStyle.classic:
        return _glossy(light, dark, size * 0.2, label, fs);
      case SkinStyle.candy:
        light = Color.lerp(light, Colors.white, 0.3)!;
        dark = Color.lerp(dark, Colors.white, 0.15)!;
        return Stack(children: [
          _glossy(light, dark, size * 0.38, label, fs, textColor: Colors.white),
          Positioned(
            left: size * 0.16,
            top: size * 0.14,
            child: Container(
              width: size * 0.14,
              height: size * 0.1,
              decoration: BoxDecoration(color: Colors.white.withAlpha(200), borderRadius: BorderRadius.circular(size)),
            ),
          ),
        ]);
      case SkinStyle.neon:
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: const Color(0xFF120C2C),
            borderRadius: BorderRadius.circular(size * 0.22),
            border: Border.all(color: light, width: max(2, size * 0.05)),
            boxShadow: [
              BoxShadow(color: light.withAlpha(glow ? 230 : 150), blurRadius: size * (glow ? 0.4 : 0.22)),
            ],
          ),
          alignment: Alignment.center,
          child: Text(label,
              maxLines: 1,
              style: TextStyle(
                color: light,
                fontSize: fs,
                fontFamily: AppFonts.display, fontWeight: FontWeight.w700,
                height: 1,
                shadows: [Shadow(color: light, blurRadius: size * 0.18)],
              )),
        );
      case SkinStyle.retro:
        final bevel = max(2.5, size * 0.07);
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: light,
            borderRadius: BorderRadius.circular(size * 0.06),
            boxShadow: [if (glow) BoxShadow(color: light, blurRadius: 16)],
          ),
          // Non-uniform bevel colours can't be combined with a radius.
          foregroundDecoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: Colors.white.withAlpha(150), width: bevel),
              left: BorderSide(color: Colors.white.withAlpha(110), width: bevel),
              bottom: BorderSide(color: dark, width: bevel),
              right: BorderSide(color: Color.lerp(dark, light, 0.3)!, width: bevel),
            ),
          ),
          alignment: Alignment.center,
          child: Text(label,
              maxLines: 1,
              style: TextStyle(
                color: Colors.white,
                fontSize: fs * 0.95,
                fontFamily: AppFonts.display, fontWeight: FontWeight.w700,
                height: 1,
                shadows: [Shadow(color: dark, offset: Offset(size * 0.03, size * 0.03))],
              )),
        );
      case SkinStyle.gem:
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(size * 0.12),
            boxShadow: [
              if (glow) BoxShadow(color: light.withAlpha(200), blurRadius: 18),
              const BoxShadow(color: Color(0x55000000), offset: Offset(0, 3), blurRadius: 4),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(size * 0.12),
            child: CustomPaint(
              painter: _GemPainter(light, dark),
              child: Center(
                child: Text(label,
                    maxLines: 1,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: fs,
                      fontFamily: AppFonts.display, fontWeight: FontWeight.w700,
                      height: 1,
                      shadows: [Shadow(color: dark, blurRadius: 3, offset: const Offset(0, 1))],
                    )),
              ),
            ),
          ),
        );
    }
  }

  Widget _glossy(Color light, Color dark, double r, String label, double fs, {Color textColor = Colors.white}) {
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
                      color: textColor,
                      fontSize: fs,
                      fontFamily: AppFonts.display, fontWeight: FontWeight.w700,
                      height: 1,
                      shadows: [Shadow(color: dark, offset: const Offset(0, 2), blurRadius: 1)],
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

class _GemPainter extends CustomPainter {
  _GemPainter(this.light, this.dark);
  final Color light, dark;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final inset = w * 0.2;
    final center = Rect.fromLTRB(inset, inset, w - inset, h - inset);
    void facet(List<Offset> pts, Color c) {
      canvas.drawPath(Path()..addPolygon(pts, true), Paint()..color = c);
    }

    facet([Offset.zero, Offset(w, 0), center.topRight, center.topLeft], Color.lerp(light, Colors.white, 0.35)!);
    facet([Offset(w, 0), Offset(w, h), center.bottomRight, center.topRight], Color.lerp(light, dark, 0.45)!);
    facet([Offset(w, h), Offset(0, h), center.bottomLeft, center.bottomRight], dark);
    facet([Offset(0, h), Offset.zero, center.topLeft, center.bottomLeft], Color.lerp(light, dark, 0.2)!);
    canvas.drawRect(
      center,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [light, Color.lerp(light, dark, 0.5)!],
        ).createShader(center),
    );
    canvas.drawLine(Offset(center.left + 3, center.top + 3), Offset(center.left + w * 0.2, center.top + 3),
        Paint()
          ..color = Colors.white.withAlpha(180)
          ..strokeWidth = max(1.5, w * 0.03)
          ..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(_GemPainter old) => old.light != light || old.dark != dark;
}

class _WildPaint extends StatefulWidget {
  const _WildPaint({required this.size, required this.skin});
  final double size;
  final SkinStyle skin;

  @override
  State<_WildPaint> createState() => _WildPaintState();
}

class _WildPaintState extends State<_WildPaint> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, _) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * (widget.skin == SkinStyle.retro ? 0.06 : 0.22)),
          gradient: SweepGradient(
            transform: GradientRotation(_c.value * 2 * pi),
            colors: const [
              Color(0xFFFF6B6B),
              Color(0xFFFFD36B),
              Color(0xFF52E5A0),
              Color(0xFF4FD1FF),
              Color(0xFFFFD36B),
              Color(0xFFFF6B6B),
            ],
          ),
          boxShadow: const [BoxShadow(color: Color(0x55000000), offset: Offset(0, 3), blurRadius: 4)],
        ),
        alignment: Alignment.center,
        child: Icon(Icons.auto_awesome_rounded, color: Colors.white, size: size * 0.55, shadows: const [
          Shadow(color: Color(0x88000000), blurRadius: 4),
        ]),
      ),
    );
  }
}

class _BombBadge extends StatelessWidget {
  const _BombBadge({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _BombPainter());
}

class _BombPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final r = s.width * 0.36;
    final c = Offset(s.width * 0.42, s.height * 0.58);
    canvas.drawCircle(c, r + 1.5, Paint()..color = Colors.white);
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFF1E1B2E));
    canvas.drawCircle(c - Offset(r * 0.35, r * 0.35), r * 0.25, Paint()..color = Colors.white.withAlpha(120));
    final fuse = Path()
      ..moveTo(c.dx + r * 0.5, c.dy - r * 0.75)
      ..quadraticBezierTo(c.dx + r * 0.9, c.dy - r * 1.3, c.dx + r * 1.25, c.dy - r * 1.15);
    canvas.drawPath(
        fuse,
        Paint()
          ..color = const Color(0xFFB08A5A)
          ..style = PaintingStyle.stroke
          ..strokeWidth = s.width * 0.07);
    canvas.drawCircle(Offset(c.dx + r * 1.3, c.dy - r * 1.2), s.width * 0.11, Paint()..color = const Color(0xFFFFC94A));
    canvas.drawCircle(Offset(c.dx + r * 1.3, c.dy - r * 1.2), s.width * 0.05, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_BombPainter old) => false;
}

class _IceOverlay extends StatelessWidget {
  const _IceOverlay({required this.size, required this.cracked});
  final double size;
  final bool cracked;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.2),
        child: CustomPaint(painter: _IcePainter(cracked)),
      ),
    );
  }
}

class _IcePainter extends CustomPainter {
  _IcePainter(this.cracked);
  final bool cracked;

  @override
  void paint(Canvas canvas, Size s) {
    final rect = Offset.zero & s;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFFE6FAFF).withAlpha(cracked ? 120 : 190),
            const Color(0xFF9EE7FF).withAlpha(cracked ? 90 : 160),
          ],
        ).createShader(rect),
    );
    final frost = Paint()
      ..color = Colors.white.withAlpha(200)
      ..strokeWidth = max(1.2, s.width * 0.025)
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(s.width * 0.12, s.height * 0.3), Offset(s.width * 0.35, s.height * 0.1), frost);
    canvas.drawLine(Offset(s.width * 0.6, s.height * 0.9), Offset(s.width * 0.9, s.height * 0.62), frost);
    canvas.drawRect(
      rect.deflate(1),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(1.5, s.width * 0.04)
        ..color = Colors.white.withAlpha(220),
    );
    if (cracked) {
      final crack = Paint()
        ..color = const Color(0xFF1F6F8B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(1.2, s.width * 0.03)
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(
        Path()
          ..moveTo(s.width * 0.5, 0)
          ..lineTo(s.width * 0.42, s.height * 0.3)
          ..lineTo(s.width * 0.6, s.height * 0.45)
          ..lineTo(s.width * 0.45, s.height * 0.7)
          ..lineTo(s.width * 0.55, s.height)
          ..moveTo(s.width * 0.6, s.height * 0.45)
          ..lineTo(s.width, s.height * 0.38)
          ..moveTo(s.width * 0.42, s.height * 0.3)
          ..lineTo(0, s.height * 0.5),
        crack,
      );
    }
  }

  @override
  bool shouldRepaint(_IcePainter old) => old.cracked != cracked;
}

class _LockedPaint extends StatelessWidget {
  const _LockedPaint({required this.size, required this.lockExp});
  final double size;
  final int lockExp;

  @override
  Widget build(BuildContext context) {
    final (light, _) = tileColors(lockExp);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.2),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF5B5F7A), Color(0xFF33364A)],
        ),
        border: Border.all(color: light.withAlpha(200), width: max(1.5, size * 0.04)),
        boxShadow: const [BoxShadow(color: Color(0x55000000), offset: Offset(0, 3), blurRadius: 4)],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.lock_rounded, color: const Color(0xFFFFD36B), size: size * 0.4),
          Text(formatValue(lockExp),
              style: TextStyle(color: light, fontSize: size * 0.22, fontFamily: AppFonts.display, fontWeight: FontWeight.w700, height: 1)),
        ],
      ),
    );
  }
}

class _BossPaint extends StatelessWidget {
  const _BossPaint({required this.size, required this.hp, required this.maxHp});
  final double size;
  final int hp;
  final int maxHp;

  @override
  Widget build(BuildContext context) {
    final frac = maxHp == 0 ? 0.0 : hp / maxHp;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(size * 0.24),
              gradient: const RadialGradient(colors: [Color(0xFFFF6B9A), Color(0xFF8E1B4A)]),
              boxShadow: [
                BoxShadow(color: const Color(0xFFFF3D7F).withAlpha(160), blurRadius: size * 0.35),
                const BoxShadow(color: Color(0x66000000), offset: Offset(0, 4), blurRadius: 6),
              ],
              border: Border.all(color: const Color(0xFFFFD36B), width: max(2, size * 0.05)),
            ),
            alignment: Alignment.center,
            child: Text('👾', style: TextStyle(fontSize: size * 0.5, height: 1)),
          ),
          Positioned(
            left: size * 0.08,
            right: size * 0.08,
            top: -size * 0.14,
            height: max(5, size * 0.12),
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF2A1030),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.white, width: 1.2),
              ),
              child: FractionallySizedBox(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: frac.clamp(0.0, 1.0),
                child: Container(
                  decoration: BoxDecoration(
                    color: Color.lerp(AppColors.danger, AppColors.good, frac),
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: -size * 0.08,
            top: -size * 0.2,
            child: Text('👑', style: TextStyle(fontSize: size * 0.32)),
          ),
        ],
      ),
    );
  }
}
