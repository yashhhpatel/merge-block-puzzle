/// App-wide constants. Swap the test ad unit IDs for real ones before
/// publishing, and fill in [privacyPolicyUrl] once it is hosted.
class AppConfig {
  AppConfig._();

  static const String appName = 'Merge Block Puzzle';
  static const String version = '1.2.0';

  static const String supportEmail = 'anjalisasani4611@gmail.com';

  static const String packageName = 'com.mergeblock.merge_block_puzzle';
  static const String playStoreUrl = 'https://play.google.com/store/apps/details?id=$packageName';

  /// Coins for watching a rewarded video in the shop.
  static const int coinsPerAd = 50;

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
  static const int boostersPerAd = 1;
  /// Banked (reward) boosters for new players; every level also grants
  /// 1 free use of each booster and 1 free hint.
  static const int startingBoosters = 0;
}
