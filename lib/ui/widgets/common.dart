import 'dart:math';

import 'package:flutter/material.dart';

import '../../game/cosmetics.dart';
import '../../services/audio_service.dart';
import '../theme.dart';

/// Full-screen themed gradient with soft glows and ambient particles
/// (orbs, bubbles, petals, fireflies or stars depending on the theme).
class GameBackground extends StatefulWidget {
  const GameBackground({super.key, required this.child, this.theme});
  final Widget child;

  /// Overrides the equipped theme (shop previews).
  final ThemeDef? theme;

  @override
  State<GameBackground> createState() => _GameBackgroundState();
}

class _GameBackgroundState extends State<GameBackground> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(seconds: 24));
    Cosmetics.instance.addListener(_onTheme);
  }

  void _onTheme() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    Cosmetics.instance.removeListener(_onTheme);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme ?? Cosmetics.instance.theme;
    if (theme.particles == Particles.none) {
      // Wooden tabletop: a static painting, no ticking animation.
      if (_c.isAnimating) _c.stop();
      return Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(child: CustomPaint(painter: WoodPainter(tones: theme.colors))),
          widget.child,
        ],
      );
    }
    if (!_c.isAnimating) _c.repeat();
    return AnimatedContainer(
      duration: const Duration(milliseconds: 600),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: theme.colors,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, _) => CustomPaint(painter: AmbientPainter(_c.value, theme)),
            ),
          ),
          widget.child,
        ],
      ),
    );
  }
}

/// Procedural oak: vertical planks with wavy grain, a few knots, plank
/// seams, a warm centre light and darker edges. Painted once per size.
class WoodPainter extends CustomPainter {
  WoodPainter({required this.tones, this.planks = 4, this.seed = 11, this.vignette = true});

  /// [light, mid, dark] wood colours.
  final List<Color> tones;
  final int planks;
  final int seed;
  final bool vignette;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rng = Random(seed);
    final w = size.width / planks;
    for (var p = 0; p < planks; p++) {
      final plank = Rect.fromLTWH(p * w, 0, w + 0.5, size.height);
      final shade = (rng.nextDouble() - 0.5) * 0.16;
      final base = Color.lerp(tones[1], shade > 0 ? tones[0] : tones[2], shade.abs() * 2)!;
      canvas.drawRect(
        plank,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [Color.lerp(base, tones[2], 0.12)!, base, Color.lerp(base, tones[0], 0.08)!, base],
            stops: const [0, 0.3, 0.65, 1],
          ).createShader(plank),
      );
      // Grain: long wavy strokes, darker and lighter.
      for (var g = 0; g < 34; g++) {
        final x0 = plank.left + rng.nextDouble() * w;
        final amp = 2 + rng.nextDouble() * 6;
        final freq = 0.004 + rng.nextDouble() * 0.01;
        final phase = rng.nextDouble() * 6.28;
        final path = Path()..moveTo(x0, 0);
        for (var y = 0.0; y <= size.height; y += 14) {
          path.lineTo(x0 + sin(y * freq + phase) * amp + sin(y * freq * 3.1) * amp * 0.3, y);
        }
        final dark = rng.nextDouble() < 0.65;
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.6 + rng.nextDouble() * 1.6
            ..color = (dark ? tones[2] : tones[0]).withAlpha(dark ? 40 + rng.nextInt(45) : 25 + rng.nextInt(30)),
        );
      }
      // Occasional knot.
      if (rng.nextDouble() < 0.7) {
        final c = Offset(plank.left + w * (0.25 + rng.nextDouble() * 0.5), size.height * rng.nextDouble());
        for (var r = 0; r < 5; r++) {
          canvas.drawOval(
            Rect.fromCenter(center: c, width: 10.0 + r * 7, height: 26.0 + r * 15),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.2
              ..color = tones[2].withAlpha(70 - r * 10),
          );
        }
        canvas.drawOval(Rect.fromCenter(center: c, width: 8, height: 16), Paint()..color = tones[2].withAlpha(110));
      }
      // Seam between planks.
      if (p > 0) {
        canvas.drawLine(Offset(plank.left, 0), Offset(plank.left, size.height),
            Paint()
              ..color = const Color(0x66301808)
              ..strokeWidth = 2);
        canvas.drawLine(Offset(plank.left + 2, 0), Offset(plank.left + 2, size.height),
            Paint()
              ..color = const Color(0x44000000)
              ..strokeWidth = 1);
      }
    }
    if (!vignette) return;
    // Warm centre light + darker edges.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -0.15),
          radius: 0.95,
          colors: [const Color(0x30FFE3B0), const Color(0x00000000), const Color(0x70301505)],
          stops: const [0, 0.55, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(WoodPainter old) => old.tones != tones || old.planks != planks || old.seed != seed;
}
class AmbientPainter extends CustomPainter {
  AmbientPainter(this.t, this.theme);
  final double t;
  final ThemeDef theme;

  static const _spots = [(0.15, 0.2, 0.35), (0.85, 0.35, 0.3), (0.3, 0.8, 0.4), (0.75, 0.9, 0.3)];

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < _spots.length; i++) {
      final (x, y, r) = _spots[i];
      final color = theme.glow[i % theme.glow.length];
      final a = 2 * pi * (t + i / _spots.length);
      final center = Offset(size.width * (x + 0.05 * sin(a)), size.height * (y + 0.03 * cos(a)));
      final radius = size.width * r;
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(colors: [color, color.withAlpha(0)])
              .createShader(Rect.fromCircle(center: center, radius: radius)),
      );
    }
    if (theme.particles == Particles.orbs) return;

    final rng = Random(7);
    final p = Paint();
    for (var i = 0; i < 26; i++) {
      final seedX = rng.nextDouble(), seedY = rng.nextDouble(), speed = 0.5 + rng.nextDouble();
      final phase = rng.nextDouble();
      final k = (t * speed + phase) % 1.0;
      switch (theme.particles) {
        case Particles.bubbles:
          final x = size.width * (seedX + 0.02 * sin((k + phase) * 12));
          final y = size.height * (1.05 - k * 1.1);
          final r = 3 + seedY * 7;
          p
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..color = Colors.white.withAlpha((70 * (1 - k)).round() + 20);
          canvas.drawCircle(Offset(x, y), r, p);
        case Particles.petals:
          final x = size.width * ((seedX + k * 0.3) % 1.0);
          final y = size.height * (k * 1.1 - 0.05);
          canvas.save();
          canvas.translate(x, y);
          canvas.rotate((k + phase) * 6);
          p
            ..style = PaintingStyle.fill
            ..color = const Color(0xFFFFC1DA).withAlpha(140);
          canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 9 + seedY * 5, height: 5 + seedY * 3), p);
          canvas.restore();
        case Particles.fireflies:
          final x = size.width * (seedX + 0.04 * sin((k + phase) * 2 * pi));
          final y = size.height * (seedY + 0.03 * cos((k * 2 + phase) * 2 * pi));
          final glow = (0.5 + 0.5 * sin((k * 3 + phase) * 2 * pi));
          p
            ..style = PaintingStyle.fill
            ..color = const Color(0xFFFFF59D).withAlpha((200 * glow).round())
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
          canvas.drawCircle(Offset(x, y), 2.2 + glow * 1.5, p);
          p.maskFilter = null;
        case Particles.stars:
          final x = size.width * seedX;
          final y = size.height * seedY;
          final tw = 0.4 + 0.6 * (0.5 + 0.5 * sin((t * speed * 6 + phase) * 2 * pi));
          p
            ..style = PaintingStyle.fill
            ..color = Colors.white.withAlpha((220 * tw).round());
          canvas.drawCircle(Offset(x, y), 0.8 + seedY * 1.6, p);
        case Particles.orbs:
        case Particles.none:
          break;
      }
    }
  }

  @override
  bool shouldRepaint(AmbientPainter old) => old.t != t || old.theme != theme;
}
/// Chunky, pressable glossy 3D toy button.
class PuffyButton extends StatefulWidget {
  const PuffyButton({
    super.key,
    required this.onTap,
    required this.child,
    this.color = AppColors.accent,
    this.shade = AppColors.accentDark,
    this.width,
    this.height = 56,
    this.radius = 18,
    this.outline,
  });

  final VoidCallback? onTap;
  final Widget child;
  final Color color;
  final Color shade;
  final double? width;
  final double height;
  final double radius;

  /// Optional rim colour (e.g. gold on secondary buttons).
  final Color? outline;

  @override
  State<PuffyButton> createState() => _PuffyButtonState();
}

class _PuffyButtonState extends State<PuffyButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    const depth = 5.0;
    final r = BorderRadius.circular(widget.radius);
    return GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapCancel: () => setState(() => _down = false),
      onTapUp: enabled
          ? (_) {
              setState(() => _down = false);
              AudioService.instance.play(Sfx.tap, volume: 0.5);
              widget.onTap!();
            }
          : null,
      child: Opacity(
        opacity: enabled ? 1 : 0.5,
        child: AnimatedScale(
          scale: _down ? 0.96 : 1,
          duration: const Duration(milliseconds: 90),
          curve: Curves.easeOut,
          child: SizedBox(
            width: widget.width,
            height: widget.height + depth,
            child: Stack(
              children: [
                // Drop shadow + darker base (the button's side).
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: widget.height,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: widget.shade,
                      borderRadius: r,
                      boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 6, offset: Offset(0, 3))],
                    ),
                  ),
                ),
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 70),
                  left: 0,
                  right: 0,
                  top: _down ? depth : 0,
                  height: widget.height,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: r,
                      border: widget.outline != null ? Border.all(color: widget.outline!, width: 2) : null,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color.lerp(widget.color, Colors.white, _down ? 0.15 : 0.28)!,
                          widget.color,
                          Color.lerp(widget.color, widget.shade, 0.35)!,
                        ],
                        stops: const [0, 0.55, 1],
                      ),
                    ),
                    child: Stack(
                      children: [
                        // Glossy highlight band.
                        Positioned(
                          left: widget.radius * 0.45,
                          right: widget.radius * 0.45,
                          top: 3,
                          height: widget.height * 0.36,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(widget.radius * 0.8),
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Colors.white.withAlpha(_down ? 60 : 105), Colors.white.withAlpha(0)],
                              ),
                            ),
                          ),
                        ),
                        Center(
                          child: DefaultTextStyle.merge(
                            style: TextStyle(
                              fontFamily: AppFonts.display,
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 20,
                              letterSpacing: 0.4,
                              shadows: [Shadow(color: widget.shade, offset: const Offset(0, 2), blurRadius: 1)],
                            ),
                            child: IconTheme.merge(
                              data: IconThemeData(
                                color: Colors.white,
                                shadows: [Shadow(color: widget.shade, offset: const Offset(0, 2))],
                              ),
                              child: widget.child,
                            ),
                          ),
                        ),
                      ],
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

/// A Material icon filled with a golden gradient and a soft drop shadow.
class GoldIcon extends StatelessWidget {
  const GoldIcon(this.icon, {super.key, this.size = 24, this.colors});
  final IconData icon;
  final double size;
  final List<Color>? colors;

  @override
  Widget build(BuildContext context) {
    final c = colors ?? const [Color(0xFFFFF1A8), AppColors.gold, AppColors.goldDeep];
    return Stack(
      children: [
        Transform.translate(
          offset: const Offset(0, 1.5),
          child: Icon(icon, size: size, color: const Color(0x66301505)),
        ),
        ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (r) => LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: c,
            stops: const [0, 0.45, 1],
          ).createShader(r),
          child: Icon(icon, size: size, color: Colors.white),
        ),
      ],
    );
  }
}

/// Dark chocolate HUD capsule with a golden-brown rim and glossy top.
class StatPill extends StatelessWidget {
  const StatPill({super.key, required this.icon, required this.label, this.iconColor});
  final IconData icon;
  final String label;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 4, 14, 4),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF4A2B17), AppColors.chocolate],
        ),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: const Color(0xFFB07A45), width: 1.6),
        boxShadow: const [
          BoxShadow(color: Color(0x55000000), blurRadius: 4, offset: Offset(0, 2)),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          iconColor == null
              ? GoldIcon(icon, size: 24)
              : Icon(icon, size: 22, color: iconColor),
          const SizedBox(width: 6),
          Text(label,
              style: const TextStyle(
                fontFamily: AppFonts.display,
                fontWeight: FontWeight.w700,
                fontSize: 18,
                color: Colors.white,
                height: 1.1,
              )),
        ],
      ),
    );
  }
}

/// Wooden panel used for dialogs and cards: a caramel frame with a dark
/// walnut inset, gold hairline, and subtle grain.
class GlassCard extends StatelessWidget {
  const GlassCard({super.key, required this.child, this.padding = const EdgeInsets.all(22)});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.woodLight, AppColors.woodMid, AppColors.woodDark],
        ),
        boxShadow: const [
          BoxShadow(color: Color(0x88301505), blurRadius: 24, offset: Offset(0, 12)),
        ],
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(23),
          border: Border.all(color: const Color(0x99FFD98A), width: 1.2),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF5C3520), AppColors.walnut, Color(0xFF3A2112)],
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: CustomPaint(
            painter: WoodPainter(
              tones: const [Color(0x00000000), Color(0x00000000), Color(0xFF1E0F06)],
              planks: 1,
              seed: 3,
              vignette: false,
            ),
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// Shows a dialog that springs in from the centre over a dark brown veil.
Future<T?> showPopDialog<T>(BuildContext context, Widget child, {bool dismissible = true}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: dismissible,
    barrierLabel: 'dialog',
    barrierColor: const Color(0xB3201006),
    transitionDuration: const Duration(milliseconds: 320),
    // Material gives dialog text the app's default style (no debug
    // underlines) and lets InkWells inside work.
    pageBuilder: (_, _, _) => Material(
      type: MaterialType.transparency,
      child: SafeArea(
        child: Center(
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: child),
        ),
      ),
    ),
    transitionBuilder: (_, anim, _, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutBack, reverseCurve: Curves.easeIn);
      return FadeTransition(
        opacity: anim,
        child: ScaleTransition(scale: Tween(begin: 0.8, end: 1.0).animate(curved), child: child),
      );
    },
  );
}