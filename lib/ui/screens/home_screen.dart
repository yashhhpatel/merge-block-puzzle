import 'dart:math';

import 'package:flutter/material.dart';

import '../../config.dart';
import '../../game/game_controller.dart';
import '../../l10n/l10n.dart';
import '../../services/ads_service.dart';
import '../../services/audio_service.dart';
import '../../services/storage.dart';
import '../theme.dart';
import '../widgets/banner_slot.dart';
import '../widgets/block_tile.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';
import '../../game/level_config.dart';
import '../../game/progression.dart';
import 'achievements_screen.dart';
import 'daily_screen.dart';
import 'game_screen.dart';
import 'levels_screen.dart';
import 'modes_screen.dart';
import 'settings_screen.dart';
import 'shop_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.showLaunchAd = false});

  /// True when arriving from the splash screen: shows the app-open ad.
  final bool showLaunchAd;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _bob =
      AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat();

  Storage get s => Storage.instance;

  @override
  void initState() {
    super.initState();
    if (widget.showLaunchAd) {
      WidgetsBinding.instance.addPostFrameCallback((_) => AdsService.instance.showAppOpen());
    }
  }

  @override
  void dispose() {
    _bob.dispose();
    super.dispose();
  }

  Future<void> _push(Widget page) async {
    AudioService.instance.play(Sfx.whoosh, volume: 0.5);
    await Navigator.of(context).push(fadeRoute(page));
    if (mounted) setState(() {});
  }

  Future<void> _openGame(GameController c) => _push(GameScreen(controller: c));

  @override
  Widget build(BuildContext context) {
    final saved = GameController.fromSave(s.savedGame);
    final todayDone = s.isDailyDone(DateTime.now());
    var i = 0;
    Duration d() => Duration(milliseconds: 120 + 70 * i++);

    return Scaffold(
      body: GameBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: Entrance(
                  offset: const Offset(0, -20),
                  child: Row(
                    children: [
                      StatPill(icon: Icons.emoji_events_rounded, label: formatScore(s.bestScore)),
                      const SizedBox(width: 8),
                      StatPill(icon: Icons.monetization_on_rounded, label: '${s.coins}'),
                      const Spacer(),
                      _RoundIcon(icon: Icons.settings_rounded, onTap: () => _push(const SettingsScreen())),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Column(
                    children: [
                      const Spacer(),
                      Entrance(delay: d(), child: _logo()),
                      const SizedBox(height: 14),
                      Entrance(
                        delay: d(),
                        child: Text(
                          AppConfig.appName.toUpperCase().replaceFirst(' ', '\n'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 38,
                            height: 1.0,
                            fontFamily: AppFonts.display, fontWeight: FontWeight.w700,
                            letterSpacing: 1.5,
                            shadows: [Shadow(color: AppColors.textShadow, offset: Offset(0, 5))],
                          ),
                        ),
                      ),
                      const Spacer(),
                      if (saved != null) ...[
                        Entrance(
                          delay: d(),
                          child: PuffyButton(
                            width: double.infinity,
                            height: 60,
                            color: AppColors.good,
                            shade: AppColors.goodDark,
                            onTap: () => _openGame(saved),
                            child: Text('${tr('continue').toUpperCase()}  •  ${tr('lv')} ${saved.level}',
                                style: const TextStyle(fontSize: 21)),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      Entrance(
                        delay: d(),
                        child: Shimmer(
                          child: PuffyButton(
                            width: double.infinity,
                            height: 60,
                            onTap: () => _openGame(GameController.start(s.unlockedLevel)),
                            child: Text(
                              '${(saved != null ? tr('newGame') : tr('play')).toUpperCase()}  •  ${tr('lv')} ${s.unlockedLevel}',
                              style: const TextStyle(fontSize: 21),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Entrance(
                        delay: d(),
                        child: PuffyButton(
                          width: double.infinity,
                          height: 56,
                          color: const Color(0xFFFF7AD9),
                          shade: const Color(0xFFC23D98),
                          onTap: () => _push(const DailyScreen()),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.calendar_month_rounded),
                              const SizedBox(width: 10),
                              Flexible(
                                child: Text(tr('dailyChallenge').toUpperCase(),
                                    overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 19)),
                              ),
                              if (!todayDone) ...[
                                const SizedBox(width: 8),
                                const Pulse(child: _Dot()),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Entrance(
                        delay: d(),
                        child: Row(
                          children: [
                            Expanded(
                              child: PuffyButton(
                                height: 52,
                                color: const Color(0xFF6FA8FF),
                                shade: const Color(0xFF3A6FD0),
                                onTap: () async {
                                  final lvl = await Navigator.of(context)
                                      .push<int>(slideRoute(const LevelsScreen()));
                                  if (lvl != null && mounted) _openGame(GameController.start(lvl));
                                },
                                child: _IconLabel(Icons.grid_view_rounded, tr('levels')),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: PuffyButton(
                                height: 52,
                                color: const Color(0xFF5FE0D0),
                                shade: const Color(0xFF14A99A),
                                onTap: () => _push(const ModesScreen()),
                                child: _IconLabel(
                                  s.unlockedLevel >= Milestones.modes ? Icons.all_inclusive_rounded : Icons.lock_rounded,
                                  tr('modes'),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Entrance(
                        delay: d(),
                        child: Row(
                          children: [
                            Expanded(
                              child: PuffyButton(
                                height: 50,
                                color: const Color(0xFFFFB36B),
                                shade: const Color(0xFFD07A2A),
                                onTap: () => _push(const ShopScreen()),
                                child: _IconLabel(Icons.storefront_rounded, tr('shop')),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  PuffyButton(
                                    height: 50,
                                    color: const Color(0xFFE85D75),
                                    shade: const Color(0xFFA8304A),
                                    onTap: () => _push(const AchievementsScreen()),
                                    child: _IconLabel(Icons.emoji_events_rounded, tr('achievements')),
                                  ),
                                  if (Achievements.claimable(s) > 0)
                                    PositionedDirectional(
                                      top: -6,
                                      end: -4,
                                      child: Pulse(
                                        amount: 0.15,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: AppColors.danger,
                                            borderRadius: BorderRadius.circular(10),
                                            border: Border.all(color: Colors.white, width: 2),
                                          ),
                                          child: Text('${Achievements.claimable(s)}',
                                              style: const TextStyle(
                                                  color: Colors.white, fontFamily: AppFonts.display, fontWeight: FontWeight.w700, fontSize: 12)),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
              const BannerSlot(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _logo() {
    const exps = [2, 4, 6, 8, 10];
    return SizedBox(
      height: 140,
      child: AnimatedBuilder(
        animation: _bob,
        builder: (_, _) => Stack(
          alignment: Alignment.center,
          children: [
            for (var i = 0; i < 5; i++)
              Transform.translate(
                offset: Offset(
                  (i - 2) * 60.0,
                  sin(2 * pi * (_bob.value + i * 0.18)) * 10 + (i - 2).abs() * 14.0,
                ),
                child: Transform.rotate(
                  angle: (i - 2) * 0.12 + sin(2 * pi * (_bob.value + i * 0.3)) * 0.04,
                  child: TilePaint(exp: exps[i], size: i == 2 ? 80 : 60, glow: i == 2),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _IconLabel extends StatelessWidget {
  const _IconLabel(this.icon, this.label);
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 22),
          const SizedBox(width: 6),
          Flexible(
            child: Text(label.toUpperCase(),
                overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17)),
          ),
        ],
      );
}

class _Dot extends StatelessWidget {
  const _Dot();

  @override
  Widget build(BuildContext context) => Container(
        width: 12,
        height: 12,
        decoration: const BoxDecoration(
          color: AppColors.accent,
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(color: AppColors.accent, blurRadius: 8)],
        ),
      );
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PuffyButton(
        width: 46,
        height: 42,
        radius: 14,
        color: const Color(0xFFB8763C),
        shade: const Color(0xFF6E3B18),
        onTap: onTap,
        child: Icon(icon, size: 26),
      );
}
