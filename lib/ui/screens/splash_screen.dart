import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../config.dart';
import '../../l10n/l10n.dart';
import '../../services/ads_service.dart';
import '../../services/audio_service.dart';
import '../../services/billing_service.dart';
import '../../services/notification_service.dart';
import '../../services/storage.dart';
import '../theme.dart';
import '../widgets/block_tile.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';
import 'home_screen.dart';
import 'onboarding_screen.dart';

/// Branded launch screen: animated icon with a loading bar underneath while
/// audio, ads and billing start up. Shown for ~2.6 s, then the home screen
/// opens and the app-open ad (test) is shown.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  static const minDuration = Duration(milliseconds: 2600);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with TickerProviderStateMixin {
  late final AnimationController _intro =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..forward();
  late final AnimationController _float =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();
  late final AnimationController _progress =
      AnimationController(vsync: this, duration: SplashScreen.minDuration)..forward();

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    final services = Future.wait([
      AudioService.instance.init(),
      AdsService.instance.init(),
      BillingService.instance.init(),
      NotificationService.instance.init(),
    ]).timeout(const Duration(seconds: 8), onTimeout: () => const []);
    await Future.wait([Future.delayed(SplashScreen.minDuration), services]);
    if (!mounted) return;
    // First launch: how-to-play pages before the home screen (no launch ad).
    final next = Storage.instance.seenOnboarding
        ? const HomeScreen(showLaunchAd: true)
        : const OnboardingScreen();
    await Navigator.of(context).pushReplacement(fadeRoute(next));
  }

  @override
  void dispose() {
    _intro.dispose();
    _float.dispose();
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final introCurve = CurvedAnimation(parent: _intro, curve: Curves.elasticOut);
    return Scaffold(
      body: GameBackground(
        child: SafeArea(
          child: Column(
            children: [
              const Spacer(flex: 3),
              AnimatedBuilder(
                animation: Listenable.merge([_intro, _float]),
                builder: (_, child) {
                  final bob = sin(_float.value * 2 * pi) * 8;
                  return Transform.translate(
                    offset: Offset(0, bob),
                    child: Transform.scale(scale: introCurve.value, child: child),
                  );
                },
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const SunRays(size: 300, color: Color(0xFFFFD36B)),
                    Container(
                      width: 150,
                      height: 150,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(38),
                        boxShadow: const [
                          BoxShadow(color: Color(0x99FFC93C), blurRadius: 40, spreadRadius: 4),
                          BoxShadow(color: Color(0x66000000), blurRadius: 20, offset: Offset(0, 12)),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(38),
                        child: Image.asset('assets/icon/icon.png', fit: BoxFit.cover),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              FadeTransition(
                opacity: CurvedAnimation(parent: _intro, curve: const Interval(0.4, 1)),
                child: Text(
                  AppConfig.appName.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontFamily: AppFonts.display, fontWeight: FontWeight.w700,
                    letterSpacing: 2,
                    shadows: [Shadow(color: AppColors.textShadow, offset: Offset(0, 4))],
                  ),
                ),
              ),
              const Spacer(flex: 2),
              _LoadingTiles(controller: _float),
              const SizedBox(height: 18),
              SizedBox(
                width: 220,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: AnimatedBuilder(
                    animation: _progress,
                    builder: (_, _) => Stack(
                      children: [
                        Container(height: 10, color: Colors.white12),
                        FractionallySizedBox(
                          widthFactor: Curves.easeInOut.transform(_progress.value),
                          child: Container(
                            height: 10,
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(colors: [Color(0xFFFF7AD9), AppColors.accent]),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(tr('loading'),
                  style: const TextStyle(color: AppColors.textDim, fontWeight: FontWeight.w700, fontSize: 15)),
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Three mini blocks hopping in a wave.
class _LoadingTiles extends StatelessWidget {
  const _LoadingTiles({required this.controller});
  final AnimationController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (_, _) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Transform.translate(
                offset: Offset(0, -max(0.0, sin((controller.value * 2 - i * 0.18) * 2 * pi)) * 16),
                child: TilePaint(exp: i + 1, size: 34),
              ),
            ),
        ],
      ),
    );
  }
}
