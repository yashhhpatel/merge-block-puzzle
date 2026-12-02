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
    _c = AnimationController(vsync: this, duration: const Duration(seconds: 24))..repeat();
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
          break;
      }
    }
  }

  @override
  bool shouldRepaint(AmbientPainter old) => old.t != t || old.theme != theme;
}
/// Chunky, pressable 3D button.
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
  });

  final VoidCallback? onTap;
  final Widget child;
  final Color color;
  final Color shade;
  final double? width;
  final double height;
  final double radius;

  @override
  State<PuffyButton> createState() => _PuffyButtonState();
}

class _PuffyButtonState extends State<PuffyButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    const depth = 5.0;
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
        child: SizedBox(
          width: widget.width,
          height: widget.height + depth,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: widget.height,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: widget.shade,
                    borderRadius: BorderRadius.circular(widget.radius),
                  ),
                ),
              ),
              AnimatedPositioned(
                duration: const Duration(milliseconds: 60),
                left: 0,
                right: 0,
                top: _down ? depth : 0,
                height: widget.height,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(widget.radius),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color.lerp(widget.color, Colors.white, 0.25)!, widget.color],
                    ),
                  ),
                  child: Center(
                    child: DefaultTextStyle.merge(
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 20,
                        letterSpacing: 0.5,
                        shadows: [Shadow(color: Color(0x55000000), offset: Offset(0, 2), blurRadius: 2)],
                      ),
                      child: IconTheme.merge(
                        data: const IconThemeData(color: Colors.white),
                        child: widget.child,
                      ),
                    ),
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

/// Small rounded capsule used for HUD counters.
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
        color: const Color(0x40000000),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: AppColors.panelBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 22, color: iconColor ?? AppColors.accent),
          const SizedBox(width: 6),
          Text(label,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Colors.white)),
        ],
      ),
    );
  }
}

/// Glass card used for dialogs.
class GlassCard extends StatelessWidget {
  const GlassCard({super.key, required this.child, this.padding = const EdgeInsets.all(22)});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF3A2C8A), Color(0xFF22195A)],
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppColors.panelBorder, width: 1.5),
        boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 30, offset: Offset(0, 12))],
      ),
      child: child,
    );
  }
}

/// Shows a dialog that springs in from the centre.
Future<T?> showPopDialog<T>(BuildContext context, Widget child, {bool dismissible = true}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: dismissible,
    barrierLabel: 'dialog',
    barrierColor: const Color(0xAA05031A),
    transitionDuration: const Duration(milliseconds: 320),
    pageBuilder: (_, _, _) => SafeArea(
      child: Center(
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 28), child: child),
      ),
    ),
    transitionBuilder: (_, anim, _, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutBack);
      return FadeTransition(
        opacity: anim,
        child: ScaleTransition(scale: Tween(begin: 0.7, end: 1.0).animate(curved), child: child),
      );
    },
  );
}
