import 'package:flutter/material.dart';

/// Visual identity: a dusk-sky backdrop with a frosted glass board and
/// glossy jewel-tone blocks.
class AppColors {
  static const bgTop = Color(0xFF1B1446);
  static const bgMid = Color(0xFF2B1F6B);
  static const bgBottom = Color(0xFF0E2A4F);
  static const panel = Color(0x33FFFFFF);
  static const panelBorder = Color(0x40FFFFFF);
  static const cell = Color(0x1AFFFFFF);
  static const accent = Color(0xFFFFC94A);
  static const accentDark = Color(0xFFE59A1A);
  static const good = Color(0xFF3DDC97);
  static const danger = Color(0xFFFF5C7A);
  static const text = Colors.white;
  static const textDim = Color(0xB3FFFFFF);
}

/// One gradient pair per power of two; repeats with a hue shift past 2^20.
const List<(Color, Color)> _tilePalette = [
  (Color(0xFF9AA5B1), Color(0xFF6B7785)), // 1 (unused)
  (Color(0xFFFF8FB1), Color(0xFFE5507E)), // 2
  (Color(0xFFFFB36B), Color(0xFFF07F2A)), // 4
  (Color(0xFFFFE066), Color(0xFFF2B705)), // 8
  (Color(0xFF8BE38B), Color(0xFF34B356)), // 16
  (Color(0xFF5FE0D0), Color(0xFF14A99A)), // 32
  (Color(0xFF6FC3FF), Color(0xFF2A84E0)), // 64
  (Color(0xFF9D8CFF), Color(0xFF6A4FE8)), // 128
  (Color(0xFFD38CFF), Color(0xFFA44AE6)), // 256
  (Color(0xFFFF7AD9), Color(0xFFD9359F)), // 512
  (Color(0xFFFF6B6B), Color(0xFFD62E3E)), // 1K
  (Color(0xFFFFD36B), Color(0xFFE08A00)), // 2K
  (Color(0xFF52E5A0), Color(0xFF0E9F6E)), // 4K
  (Color(0xFF4FD1FF), Color(0xFF0077C8)), // 8K
  (Color(0xFFB794FF), Color(0xFF5B2DC9)), // 16K
  (Color(0xFFFF9EC7), Color(0xFFC2185B)), // 32K
  (Color(0xFFFFE08A), Color(0xFFBF7A00)), // 64K
  (Color(0xFF80FFEA), Color(0xFF009688)), // 128K
  (Color(0xFF8FB8FF), Color(0xFF1E40AF)), // 256K
  (Color(0xFFE0A8FF), Color(0xFF7E22CE)), // 512K
  (Color(0xFFFFFFFF), Color(0xFFB0B8C8)), // 1M
];

(Color, Color) tileColors(int exp) {
  if (exp < _tilePalette.length) return _tilePalette[exp];
  final base = _tilePalette[1 + (exp - 1) % (_tilePalette.length - 1)];
  final shift = HSLColor.fromColor(base.$1);
  final shift2 = HSLColor.fromColor(base.$2);
  return (
    shift.withHue((shift.hue + 30) % 360).toColor(),
    shift2.withHue((shift2.hue + 30) % 360).toColor(),
  );
}

/// 1024 → "1K", 1048576 → "1M".
String formatValue(int exp) {
  if (exp >= 40) return '2^$exp';
  final v = 1 << exp;
  if (exp >= 30) return '${v >> 30}G';
  if (exp >= 20) return '${v >> 20}M';
  if (exp >= 10) return '${v >> 10}K';
  return '$v';
}

String formatScore(int n) {
  final s = n.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

ThemeData buildTheme() => ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.bgTop,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF6A4FE8),
        brightness: Brightness.dark,
      ),
      fontFamily: 'Roboto',
    );
