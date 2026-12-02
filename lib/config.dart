/// App-wide constants. Swap the test ad unit IDs for real ones before
/// publishing, and fill in [privacyPolicyUrl] once it is hosted.
class AppConfig {
  AppConfig._();

  static const String appName = 'Merge Block Puzzle';
  static const String version = '1.1.0';

  static const String supportEmail = 'anjalisasani4611@gmail.com';

  /// Leave empty until the hosted policy URL is available; the Privacy
  /// Policy page shows a "coming soon" state meanwhile.
  static const String privacyPolicyUrl = '';

  /// Google Play subscription product (create it in Play Console with a
  /// monthly base plan priced at ₹299).
  static const String removeAdsProductId = 'remove_ads_monthly';
  static const String removeAdsFallbackPrice = '₹299';

  // Google's official Android *test* ad units.
  static const String appOpenAdUnit = 'ca-app-pub-3940256099942544/9257395921';
  static const String bannerAdUnit = 'ca-app-pub-3940256099942544/6300978111';
  static const String interstitialAdUnit = 'ca-app-pub-3940256099942544/1033173712';
  static const String rewardedAdUnit = 'ca-app-pub-3940256099942544/5224354917';

  /// Boosters granted per completed rewarded video.
  static const int boostersPerAd = 2;
  static const int startingBoosters = 3;
}
