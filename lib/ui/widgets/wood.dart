import 'package:flutter/material.dart';

import '../theme.dart';
import 'common.dart';

/// The game board: a thick caramel wooden frame set into the table, with a
/// deep chocolate interior. [highlight] tints the rim for Smash/Swap modes.
class WoodenBoard extends StatelessWidget {
  const WoodenBoard({super.key, required this.child, this.highlight});
  final Widget child;
  final Color? highlight;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFC98D52), AppColors.frame, Color(0xFF5E3519)],
        ),
        border: Border.all(color: highlight ?? const Color(0xFF3A200E), width: highlight != null ? 3 : 1.5),
        boxShadow: [
          // Sunk into the tabletop: soft contact shadow + warm rim light.
          const BoxShadow(color: Color(0x80301505), blurRadius: 18, offset: Offset(0, 10)),
          if (highlight != null) BoxShadow(color: highlight!.withAlpha(110), blurRadius: 20),
        ],
      ),
      child: Stack(
        children: [
          // Frame grain.
          Positioned.fill(
            child: IgnorePointer(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: CustomPaint(
                  painter: WoodPainter(
                    tones: const [Color(0x00000000), Color(0x00000000), Color(0xFF3A200E)],
                    planks: 1,
                    seed: 7,
                    vignette: false,
                  ),
                ),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              color: AppColors.chocolate,
              border: Border.all(color: const Color(0xFF1A0D05), width: 2),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF1E0F06), AppColors.chocolate, Color(0xFF341E10)],
                stops: [0, 0.12, 1],
              ),
            ),
            child: child,
          ),
        ],
      ),
    );
  }
}

/// An empty board slot: dark chocolate, lighter inset rim, inner shadow.
class InsetCell extends StatelessWidget {
  const InsetCell({super.key, required this.size});
  final double size;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(size * 0.2);
    return Container(
      decoration: BoxDecoration(
        borderRadius: r,
        color: AppColors.cellRim,
      ),
      padding: EdgeInsets.only(bottom: size * 0.04, left: 1, right: 1, top: 0),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: r,
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF140A04), AppColors.cell, Color(0xFF331D0F)],
            stops: [0, 0.25, 1],
          ),
        ),
      ),
    );
  }
}

/// Wooden title plaque for headings on panels.
class WoodPlaque extends StatelessWidget {
  const WoodPlaque({super.key, required this.text, this.fontSize = 24});
  final String text;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF2C98C), AppColors.woodLight, AppColors.woodMid],
        ),
        border: Border.all(color: const Color(0xFF7A4A24), width: 2),
        boxShadow: const [BoxShadow(color: Color(0x66301505), blurRadius: 6, offset: Offset(0, 3))],
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: AppFonts.display,
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          color: const Color(0xFF5A2E12),
          shadows: const [Shadow(color: Color(0x88FFF1D0), offset: Offset(0, 1.5))],
        ),
      ),
    );
  }
}
