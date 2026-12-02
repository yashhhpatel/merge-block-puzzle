import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../../config.dart';
import '../../services/ads_service.dart';

/// Standard 320×50 banner. The slot's height is reserved up front so the
/// layout never jumps when the ad arrives; it collapses for ad-free users.
class BannerSlot extends StatefulWidget {
  const BannerSlot({super.key, this.delay = const Duration(milliseconds: 600)});

  /// Load after the screen has settled so the banner appears "after the
  /// home screen loads".
  final Duration delay;

  @override
  State<BannerSlot> createState() => _BannerSlotState();
}

class _BannerSlotState extends State<BannerSlot> {
  BannerAd? _ad;
  bool _loaded = false;

  AdsService get _ads => AdsService.instance;

  @override
  void initState() {
    super.initState();
    _ads.addListener(_onAdsChanged);
    Future.delayed(widget.delay, _load);
  }

  void _onAdsChanged() {
    if (!mounted) return;
    if (_ads.adFree) {
      _ad?.dispose();
      _ad = null;
      _loaded = false;
    } else if (_ad == null) {
      _load();
    }
    setState(() {});
  }

  void _load() {
    if (!mounted || _ad != null || _ads.adFree || !_ads.ready) return;
    _ad = BannerAd(
      adUnitId: AppConfig.bannerAdUnit,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          if (mounted) setState(() => _loaded = true);
        },
        onAdFailedToLoad: (ad, _) {
          ad.dispose();
          _ad = null;
          if (mounted) setState(() => _loaded = false);
        },
      ),
    )..load();
  }

  @override
  void dispose() {
    _ads.removeListener(_onAdsChanged);
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_ads.adFree) return const SizedBox.shrink();
    final size = AdSize.banner;
    return SizedBox(
      width: double.infinity,
      height: size.height.toDouble() + 8,
      child: Center(
        child: AnimatedOpacity(
          opacity: _loaded ? 1 : 0,
          duration: const Duration(milliseconds: 400),
          child: SizedBox(
            width: size.width.toDouble(),
            height: size.height.toDouble(),
            child: _loaded && _ad != null ? AdWidget(ad: _ad!) : null,
          ),
        ),
      ),
    );
  }
}
