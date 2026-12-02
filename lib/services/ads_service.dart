import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../config.dart';
import 'audio_service.dart';
import 'storage.dart';

/// Wraps Google Mobile Ads: consent, app-open, interstitial and rewarded
/// ads. Every `show*` call is safe to make at any time — it simply returns
/// when no ad is available or the player has bought ad-free.
class AdsService extends ChangeNotifier {
  AdsService._();
  static final AdsService instance = AdsService._();

  bool _ready = false;
  AppOpenAd? _appOpen;
  InterstitialAd? _interstitial;
  RewardedAd? _rewarded;
  bool _loadingRewarded = false;
  bool _showingFullScreen = false;

  bool get ready => _ready;
  bool get adFree => Storage.instance.adFree;
  bool get rewardedReady => _rewarded != null;

  /// Called by billing when the subscription state changes.
  void setAdFree(bool value) {
    if (Storage.instance.adFree == value) return;
    Storage.instance.adFree = value;
    if (value) {
      _appOpen?.dispose();
      _appOpen = null;
      _interstitial?.dispose();
      _interstitial = null;
    } else if (_ready) {
      _loadAppOpen();
      _loadInterstitial();
    }
    notifyListeners();
  }

  Future<void> init() async {
    try {
      await _gatherConsent().timeout(const Duration(seconds: 8), onTimeout: () {});
      if (!await ConsentInformation.instance.canRequestAds()) return;
      await MobileAds.instance.initialize();
      _ready = true;
      if (!adFree) {
        _loadAppOpen();
        _loadInterstitial();
      }
      _loadRewarded();
      notifyListeners();
    } catch (e) {
      debugPrint('Ads init failed: $e');
    }
  }

  Future<void> _gatherConsent() {
    final done = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () async {
        await ConsentForm.loadAndShowConsentFormIfRequired((_) {
          if (!done.isCompleted) done.complete();
        });
        if (!done.isCompleted) done.complete();
      },
      (_) {
        if (!done.isCompleted) done.complete();
      },
    );
    return done.future;
  }

  // ------------------------------------------------------------ app open --

  void _loadAppOpen() {
    AppOpenAd.load(
      adUnitId: AppConfig.appOpenAdUnit,
      request: const AdRequest(),
      adLoadCallback: AppOpenAdLoadCallback(
        onAdLoaded: (ad) => _appOpen = ad,
        onAdFailedToLoad: (e) => debugPrint('App open failed: $e'),
      ),
    );
  }

  /// Waits up to [wait] for the launch ad to finish loading, then shows it.
  Future<void> showAppOpen({Duration wait = const Duration(milliseconds: 1500)}) async {
    if (!_ready || adFree) return;
    final until = DateTime.now().add(wait);
    while (_appOpen == null && DateTime.now().isBefore(until)) {
      await Future.delayed(const Duration(milliseconds: 100));
    }
    final ad = _appOpen;
    if (ad == null) return;
    _appOpen = null;
    await _present(ad, (cb) => ad.fullScreenContentCallback = cb, ad.show);
  }

  // -------------------------------------------------------- interstitial --

  void _loadInterstitial() {
    InterstitialAd.load(
      adUnitId: AppConfig.interstitialAdUnit,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) => _interstitial = ad,
        onAdFailedToLoad: (e) => debugPrint('Interstitial failed: $e'),
      ),
    );
  }

  /// Shows an interstitial if one is loaded; completes once it is closed.
  Future<void> showInterstitial() async {
    if (!_ready || adFree) return;
    final ad = _interstitial;
    if (ad == null) {
      _loadInterstitial();
      return;
    }
    _interstitial = null;
    await _present(ad, (cb) => ad.fullScreenContentCallback = cb, ad.show);
    if (!adFree) _loadInterstitial();
  }

  // ------------------------------------------------------------- rewarded --

  void _loadRewarded() {
    if (_loadingRewarded || _rewarded != null || !_ready) return;
    _loadingRewarded = true;
    RewardedAd.load(
      adUnitId: AppConfig.rewardedAdUnit,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _rewarded = ad;
          _loadingRewarded = false;
          notifyListeners();
        },
        onAdFailedToLoad: (e) {
          _loadingRewarded = false;
          debugPrint('Rewarded failed: $e');
          Future.delayed(const Duration(seconds: 20), _loadRewarded);
        },
      ),
    );
  }

  /// Shows a rewarded video. Returns true only if the player watched it
  /// long enough to earn the reward.
  Future<bool> showRewarded() async {
    final ad = _rewarded;
    if (ad == null) {
      _loadRewarded();
      return false;
    }
    _rewarded = null;
    notifyListeners();
    var earned = false;
    await _present(
      ad,
      (cb) => ad.fullScreenContentCallback = cb,
      () => ad.show(onUserEarnedReward: (_, _) => earned = true),
    );
    _loadRewarded();
    return earned;
  }

  // -------------------------------------------------------------- shared --

  Future<void> _present<T extends Ad>(
    T ad,
    void Function(FullScreenContentCallback<T>) setCallback,
    Future<void> Function() show,
  ) async {
    if (_showingFullScreen) {
      ad.dispose();
      return;
    }
    _showingFullScreen = true;
    final closed = Completer<void>();
    void finish() {
      ad.dispose();
      if (!closed.isCompleted) closed.complete();
    }

    setCallback(FullScreenContentCallback<T>(
      onAdShowedFullScreenContent: (_) => AudioService.instance.pauseMusic(),
      onAdDismissedFullScreenContent: (_) => finish(),
      onAdFailedToShowFullScreenContent: (_, _) => finish(),
    ));
    try {
      await show();
      await closed.future.timeout(const Duration(minutes: 3), onTimeout: () {});
    } catch (_) {
      finish();
    } finally {
      _showingFullScreen = false;
      AudioService.instance.resumeMusic();
    }
  }
}
