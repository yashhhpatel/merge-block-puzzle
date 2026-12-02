import 'dart:math';

import 'package:flutter/material.dart';

import '../../services/audio_service.dart';
import '../theme.dart';

/// Full-screen dusk gradient with slowly drifting soft orbs.
class GameBackground extends StatefulWidget {
  const GameBackground({super.key, required this.child});
  final Widget child;

  @override
  State<GameBackground> createState() => _GameBackgroundState();
}

class _GameBackgroundState extends State<GameBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 24))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.bgTop, AppColors.bgMid, AppColors.bgBottom],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, _) => CustomPaint(painter: _OrbPainter(_c.value)),
            ),
          ),
          widget.child,
        ],
      ),
    );
  }
}

class _OrbPainter extends CustomPainter {
  _OrbPainter(this.t);
  final double t;

  static const _orbs = [
    (0.15, 0.2, 0.35, Color(0x22FF7AD9)),
    (0.85, 0.35, 0.3, Color(0x226FC3FF)),
    (0.3, 0.8, 0.4, Color(0x1A52E5A0)),
    (0.75, 0.9, 0.3, Color(0x1AFFD36B)),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < _orbs.length; i++) {
      final (x, y, r, color) = _orbs[i];
      final a = 2 * pi * (t + i / _orbs.length);
      final center = Offset(
        size.width * (x + 0.05 * sin(a)),
        size.height * (y + 0.03 * cos(a)),
      );
      final radius = size.width * r;
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(colors: [color, color.withAlpha(0)])
              .createShader(Rect.fromCircle(center: center, radius: radius)),
      );
    }
  }

  @override
  bool shouldRepaint(_OrbPainter old) => old.t != t;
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
