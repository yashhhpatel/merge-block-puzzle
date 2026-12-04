import 'package:flutter/material.dart';

import '../services/storage.dart';
import 'level_config.dart';

enum SkinStyle { classic, candy, neon, gem, retro }

enum Particles { none, orbs, bubbles, petals, fireflies, stars }

class SkinDef {
  const SkinDef(this.id, this.style, {this.price = 0, this.unlockLevel = 0});
  final String id;
  final SkinStyle style;
  final int price;

  /// Free once this level is reached (0 = no level gate).
  final int unlockLevel;

  String get nameKey => 'skin_$id';
}

/// Music parameters fed to the synthesiser for each theme.
class MusicSpec {
  const MusicSpec({required this.bpm, required this.transpose, required this.progression, required this.minor});
  final double bpm;
  final int transpose;
  final int progression;
  final bool minor;
}

class ThemeDef {
  const ThemeDef(
    this.id, {
    required this.colors,
    required this.glow,
    required this.particles,
    required this.music,
    this.price = 0,
  });

  final String id;
  final List<Color> colors; // top, middle, bottom
  final List<Color> glow;
  final Particles particles;
  final MusicSpec music;
  final int price;

  String get nameKey => 'theme_$id';
}

/// Catalogue + current selection for block skins and themes.
class Cosmetics extends ChangeNotifier {
  Cosmetics._();
  static final Cosmetics instance = Cosmetics._();

  static const skins = [
    SkinDef('classic', SkinStyle.classic),
    SkinDef('candy', SkinStyle.candy, unlockLevel: Milestones.firstSkin),
    SkinDef('neon', SkinStyle.neon, price: 600),
    SkinDef('retro', SkinStyle.retro, price: 800),
    SkinDef('gem', SkinStyle.gem, price: 1200),
  ];

  static const themes = [
    // Default look: a static oak tabletop (colours = light, mid, dark wood).
    ThemeDef(
      'wood',
      colors: [Color(0xFFD9A066), Color(0xFFB07A45), Color(0xFF6E4220)],
      glow: [Color(0x00000000)],
      particles: Particles.none,
      music: MusicSpec(bpm: 92, transpose: -2, progression: 0, minor: false),
    ),
    ThemeDef(
      'dusk',
      colors: [Color(0xFF1B1446), Color(0xFF2B1F6B), Color(0xFF0E2A4F)],
      glow: [Color(0x22FF7AD9), Color(0x226FC3FF), Color(0x1A52E5A0), Color(0x1AFFD36B)],
      particles: Particles.orbs,
      music: MusicSpec(bpm: 100, transpose: 0, progression: 0, minor: false),
    ),
    ThemeDef(
      'ocean',
      colors: [Color(0xFF062A4A), Color(0xFF0B4F6C), Color(0xFF05324A)],
      glow: [Color(0x2240E0D0), Color(0x226FC3FF), Color(0x1A9DF9FF), Color(0x1A2EC4B6)],
      particles: Particles.bubbles,
      music: MusicSpec(bpm: 84, transpose: 2, progression: 1, minor: false),
      price: 700,
    ),
    ThemeDef(
      'sakura',
      colors: [Color(0xFF3A1238), Color(0xFF6B2559), Color(0xFF2E1A47)],
      glow: [Color(0x26FF9EC7), Color(0x22FFD1E8), Color(0x1AFFB36B), Color(0x1AB794FF)],
      particles: Particles.petals,
      music: MusicSpec(bpm: 92, transpose: 5, progression: 2, minor: false),
      price: 900,
    ),
    ThemeDef(
      'forest',
      colors: [Color(0xFF0B2218), Color(0xFF143D2B), Color(0xFF0A1F2A)],
      glow: [Color(0x228BE38B), Color(0x22FFE066), Color(0x1A3DDC97), Color(0x1A5FE0D0)],
      particles: Particles.fireflies,
      music: MusicSpec(bpm: 96, transpose: -3, progression: 3, minor: true),
      price: 900,
    ),
    ThemeDef(
      'space',
      colors: [Color(0xFF05030F), Color(0xFF120B2E), Color(0xFF020611)],
      glow: [Color(0x22B794FF), Color(0x1A6FC3FF), Color(0x14FF7AD9), Color(0x14FFFFFF)],
      particles: Particles.stars,
      music: MusicSpec(bpm: 72, transpose: -5, progression: 4, minor: true),
      price: 1500,
    ),
  ];

  Storage get _s => Storage.instance;

  SkinDef get skin => skins.firstWhere((k) => k.id == _s.skin, orElse: () => skins.first);
  ThemeDef get theme => themes.firstWhere((t) => t.id == _s.theme, orElse: () => themes.first);
  SkinStyle get skinStyle => skin.style;

  bool ownsSkin(SkinDef k) =>
      _s.ownedSkins.contains(k.id) || (k.unlockLevel > 0 && _s.unlockedLevel >= k.unlockLevel);

  bool ownsTheme(ThemeDef t) => _s.ownedThemes.contains(t.id);

  /// Themes are sold from level 50; skins with a level gate are free there.
  bool themeAvailable(ThemeDef t) => t.price == 0 || _s.unlockedLevel >= Milestones.themes;

  bool buySkin(SkinDef k) => _buy(k.price, () => _s.addSkin(k.id));
  bool buyTheme(ThemeDef t) => themeAvailable(t) && _buy(t.price, () => _s.addTheme(t.id));

  bool _buy(int price, VoidCallback grant) {
    if (_s.coins < price) return false;
    _s.coins = _s.coins - price;
    grant();
    notifyListeners();
    return true;
  }

  void equipSkin(SkinDef k) {
    if (!ownsSkin(k)) return;
    _s.skin = k.id;
    notifyListeners();
  }

  void equipTheme(ThemeDef t) {
    if (!ownsTheme(t)) return;
    _s.theme = t.id;
    notifyListeners();
  }
}
