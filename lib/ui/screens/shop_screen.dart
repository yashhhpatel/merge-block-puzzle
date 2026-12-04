import 'package:flutter/material.dart';

import '../../config.dart';
import '../../game/cosmetics.dart';
import '../../game/level_config.dart';
import '../../l10n/l10n.dart';
import '../../services/ads_service.dart';
import '../../services/audio_service.dart';
import '../../services/storage.dart';
import '../theme.dart';
import '../widgets/block_tile.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';

/// Coin shop for block skins and themes (background + music).
class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key, this.initialTab = 0});
  final int initialTab;

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  late int _tab = widget.initialTab;
  final cos = Cosmetics.instance;
  final store = Storage.instance;

  void _toast(String msg) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating));
  }

  Future<bool> _confirm(String name, int price) async {
    final ok = await showPopDialog<bool>(
      context,
      GlassCard(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.shopping_bag_rounded, color: AppColors.accent, size: 52),
            const SizedBox(height: 12),
            Text(
              tr('buyFor', {'name': name, 'price': price}),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: PuffyButton(
                    color: const Color(0xFFB8763C),
                    shade: const Color(0xFF6E3B18),
                    onTap: () => Navigator.pop(context, false),
                    child: Text(tr('cancel')),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: PuffyButton(
                    color: AppColors.good,
                    shade: AppColors.goodDark,
                    onTap: () => Navigator.pop(context, true),
                    child: Text(tr('buy')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    return ok == true;
  }

  Future<void> _onSkin(SkinDef k) async {
    if (cos.ownsSkin(k)) {
      cos.equipSkin(k);
      AudioService.instance.play(Sfx.star, volume: 0.6);
      setState(() {});
      return;
    }
    if (k.unlockLevel > 0) {
      _toast(tr('reachLevel', {'n': k.unlockLevel}));
      return;
    }
    if (store.coins < k.price) return _toast(tr('notEnoughCoins'));
    if (!await _confirm(tr(k.nameKey), k.price)) return;
    if (cos.buySkin(k)) {
      cos.equipSkin(k);
      AudioService.instance.play(Sfx.coin);
      setState(() {});
    }
  }

  Future<void> _onTheme(ThemeDef t) async {
    if (cos.ownsTheme(t)) {
      cos.equipTheme(t);
      AudioService.instance.applyTheme(t);
      AudioService.instance.play(Sfx.star, volume: 0.6);
      setState(() {});
      return;
    }
    if (!cos.themeAvailable(t)) {
      _toast(tr('reachLevel', {'n': Milestones.themes}));
      return;
    }
    if (store.coins < t.price) return _toast(tr('notEnoughCoins'));
    if (!await _confirm(tr(t.nameKey), t.price)) return;
    if (cos.buyTheme(t)) {
      cos.equipTheme(t);
      AudioService.instance.applyTheme(t);
      AudioService.instance.play(Sfx.coin);
      setState(() {});
    }
  }

  Future<void> _freeCoins() async {
    if (!AdsService.instance.rewardedReady) {
      AdsService.instance.showRewarded(); // kicks off a load
      return _toast(tr('adNotReady'));
    }
    final earned = await AdsService.instance.showRewarded();
    if (!earned || !mounted) return;
    store.coins = store.coins + AppConfig.coinsPerAd;
    AudioService.instance.play(Sfx.coin);
    _toast('+${AppConfig.coinsPerAd} ${tr('coins')}');
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GameBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 8, 16, 4),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const BackButtonIcon(),
                      color: Colors.white,
                      iconSize: 28,
                    ),
                    Expanded(
                      child: Text(tr('shop'),
                          style: const TextStyle(color: Colors.white, fontSize: 26, fontFamily: AppFonts.display, fontWeight: FontWeight.w700)),
                    ),
                    StatPill(icon: Icons.monetization_on_rounded, label: '${store.coins}'),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: _Tabs(
                  labels: [tr('skins'), tr('themes')],
                  index: _tab,
                  onChanged: (i) {
                    AudioService.instance.play(Sfx.tap, volume: 0.5);
                    setState(() => _tab = i);
                  },
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  transitionBuilder: (c, a) => FadeTransition(
                    opacity: a,
                    child: SlideTransition(
                      position: Tween(begin: const Offset(0, 0.04), end: Offset.zero).animate(a),
                      child: c,
                    ),
                  ),
                  child: _tab == 0 ? _skinsGrid() : _themesList(),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 14),
                child: PuffyButton(
                  width: double.infinity,
                  height: 52,
                  color: AppColors.good,
                  shade: AppColors.goodDark,
                  onTap: _freeCoins,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.smart_display_rounded, size: 26),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(tr('watchForCoins', {'n': AppConfig.coinsPerAd}),
                            overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16)),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _skinsGrid() {
    return GridView.builder(
      key: const ValueKey('skins'),
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 14,
        crossAxisSpacing: 14,
        childAspectRatio: 0.86,
      ),
      itemCount: Cosmetics.skins.length,
      itemBuilder: (_, i) {
        final k = Cosmetics.skins[i];
        final owned = cos.ownsSkin(k);
        final inUse = cos.skin.id == k.id;
        return Entrance(
          delay: Duration(milliseconds: 50 * i),
          child: _ItemCard(
            selected: inUse,
            onTap: () => _onSkin(k),
            preview: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final e in const [2, 5, 9])
                  Padding(
                    padding: const EdgeInsets.all(3),
                    child: TilePaint(exp: e, size: 40, style: k.style),
                  ),
              ],
            ),
            title: tr(k.nameKey),
            footer: _status(owned: owned, inUse: inUse, price: k.price, level: k.unlockLevel),
          ),
        );
      },
    );
  }

  Widget _themesList() {
    return ListView.separated(
      key: const ValueKey('themes'),
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
      itemCount: Cosmetics.themes.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, i) {
        final t = Cosmetics.themes[i];
        final owned = cos.ownsTheme(t);
        final inUse = cos.theme.id == t.id;
        final available = cos.themeAvailable(t);
        return Entrance(
          delay: Duration(milliseconds: 50 * i),
          child: _ItemCard(
            selected: inUse,
            onTap: () => _onTheme(t),
            horizontal: true,
            preview: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: 110,
                height: 84,
                child: GameBackground(
                  theme: t,
                  child: const Center(child: Icon(Icons.music_note_rounded, color: Colors.white70)),
                ),
              ),
            ),
            title: tr(t.nameKey),
            subtitle: tr('themeDesc'),
            footer: _status(
              owned: owned,
              inUse: inUse,
              price: t.price,
              level: available ? 0 : Milestones.themes,
            ),
          ),
        );
      },
    );
  }

  Widget _status({required bool owned, required bool inUse, required int price, required int level}) {
    if (inUse) return _Pill(text: tr('equipped'), color: AppColors.good, icon: Icons.check_rounded);
    if (owned) return _Pill(text: tr('equip'), color: const Color(0xFF6FA8FF));
    if (level > 0 && store.unlockedLevel < level) {
      return _Pill(text: tr('reachLevel', {'n': level}), color: Colors.white38, icon: Icons.lock_rounded);
    }
    return _Pill(text: '$price', color: AppColors.accent, icon: Icons.monetization_on_rounded);
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs({required this.labels, required this.index, required this.onChanged});
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 46,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: const Color(0x33000000), borderRadius: BorderRadius.circular(16)),
      child: LayoutBuilder(
        builder: (_, box) {
          final w = box.maxWidth / labels.length;
          return Stack(
            children: [
              AnimatedPositionedDirectional(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutBack,
                start: w * index,
                width: w,
                top: 0,
                bottom: 0,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFFFFD36B), AppColors.accentDark]),
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < labels.length; i++)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onChanged(i),
                        child: Center(
                          child: Text(labels[i],
                              style: TextStyle(
                                color: i == index ? Colors.white : AppColors.textDim,
                                fontFamily: AppFonts.display, fontWeight: FontWeight.w700,
                                fontSize: 15.5,
                              )),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({
    required this.selected,
    required this.onTap,
    required this.preview,
    required this.title,
    required this.footer,
    this.subtitle,
    this.horizontal = false,
  });

  final bool selected;
  final VoidCallback onTap;
  final Widget preview;
  final String title;
  final String? subtitle;
  final Widget footer;
  final bool horizontal;

  @override
  Widget build(BuildContext context) {
    final text = Column(
      crossAxisAlignment: horizontal ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title, style: const TextStyle(color: Colors.white, fontSize: 17, fontFamily: AppFonts.display, fontWeight: FontWeight.w700)),
        if (subtitle != null)
          Text(subtitle!, style: const TextStyle(color: AppColors.textDim, fontSize: 12.5, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        footer,
      ],
    );
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? const Color(0x66000000) : const Color(0x44000000),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? AppColors.accent : AppColors.panelBorder, width: selected ? 2.5 : 1.2),
          boxShadow: selected ? const [BoxShadow(color: Color(0x55FFC94A), blurRadius: 16)] : null,
        ),
        child: horizontal
            ? Row(children: [preview, const SizedBox(width: 14), Expanded(child: text)])
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [Expanded(child: Center(child: preview)), text],
              ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, required this.color, this.icon});
  final String text;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color.withAlpha(50),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withAlpha(170)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) Icon(icon, size: 15, color: color),
            if (icon != null) const SizedBox(width: 4),
            Flexible(
              child: Text(text,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: color, fontFamily: AppFonts.display, fontWeight: FontWeight.w700, fontSize: 13)),
            ),
          ],
        ),
      );
}
