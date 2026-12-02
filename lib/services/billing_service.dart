import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import '../config.dart';
import 'ads_service.dart';

enum BillingStatus { idle, purchasing, restored, nothingToRestore, error }

/// Google Play Billing for the monthly "Remove Ads" subscription.
///
/// Without a backend the subscription is verified on-device: on every
/// launch we ask Play for the user's active purchases and turn ads back on
/// when the subscription has lapsed.
class BillingService extends ChangeNotifier {
  BillingService._();
  static final BillingService instance = BillingService._();

  final InAppPurchase _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _sub;

  bool available = false;
  ProductDetails? product;
  BillingStatus status = BillingStatus.idle;
  bool _restoring = false;
  bool _restoreFound = false;

  String get price => product?.price ?? AppConfig.removeAdsFallbackPrice;
  bool get subscribed => AdsService.instance.adFree;

  Future<void> init() async {
    try {
      available = await _iap.isAvailable();
      if (!available) return;
      _sub ??= _iap.purchaseStream.listen(_onPurchases, onError: (_) {
        status = BillingStatus.error;
        notifyListeners();
      });
      final resp = await _iap.queryProductDetails({AppConfig.removeAdsProductId});
      if (resp.productDetails.isNotEmpty) product = resp.productDetails.first;
      await _syncActiveSubscription();
      notifyListeners();
    } catch (e) {
      debugPrint('Billing init failed: $e');
    }
  }

  Future<void> _syncActiveSubscription() async {
    final addition = _iap.getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();
    final past = await addition.queryPastPurchases();
    if (past.error != null) return; // keep cached state when offline
    final active = past.pastPurchases.any((p) =>
        p.productID == AppConfig.removeAdsProductId &&
        (p.status == PurchaseStatus.purchased || p.status == PurchaseStatus.restored));
    for (final p in past.pastPurchases) {
      if (p.pendingCompletePurchase) await _iap.completePurchase(p);
    }
    AdsService.instance.setAdFree(active);
  }

  Future<void> buy() async {
    if (!available || product == null) {
      status = BillingStatus.error;
      notifyListeners();
      return;
    }
    status = BillingStatus.purchasing;
    notifyListeners();
    try {
      await _iap.buyNonConsumable(purchaseParam: PurchaseParam(productDetails: product!));
    } catch (_) {
      status = BillingStatus.error;
      notifyListeners();
    }
  }

  Future<void> restore() async {
    if (!available) {
      status = BillingStatus.error;
      notifyListeners();
      return;
    }
    _restoring = true;
    _restoreFound = false;
    await _iap.restorePurchases();
    // Restored purchases arrive on the stream; give it a moment.
    await Future.delayed(const Duration(seconds: 2));
    if (_restoring) {
      _restoring = false;
      status = _restoreFound ? BillingStatus.restored : BillingStatus.nothingToRestore;
      if (!_restoreFound) await _syncActiveSubscription();
      notifyListeners();
    }
  }

  Future<void> _onPurchases(List<PurchaseDetails> list) async {
    for (final p in list) {
      if (p.productID != AppConfig.removeAdsProductId) continue;
      switch (p.status) {
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          AdsService.instance.setAdFree(true);
          if (_restoring) _restoreFound = true;
          status = p.status == PurchaseStatus.restored ? BillingStatus.restored : BillingStatus.idle;
        case PurchaseStatus.error:
          status = BillingStatus.error;
        case PurchaseStatus.canceled:
          status = BillingStatus.idle;
        case PurchaseStatus.pending:
          status = BillingStatus.purchasing;
      }
      if (p.pendingCompletePurchase) await _iap.completePurchase(p);
    }
    notifyListeners();
  }

  void clearStatus() {
    status = BillingStatus.idle;
    notifyListeners();
  }
}
