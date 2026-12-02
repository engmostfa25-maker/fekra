import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Google Play Billing wrapper.
///
/// Product IDs must be created in Play Console (Monetize > Subscriptions) with
/// exactly these IDs. Purchases are verified server-side by the
/// `verify-play-purchase` Edge Function before Pro is unlocked.
class BillingService {
  static const String monthlyId = 'fekra_pro_monthly';
  static const String annualId = 'fekra_pro_annual';
  static const Set<String> productIds = {monthlyId, annualId};

  final InAppPurchase _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _sub;

  /// Called after the server confirms the purchase.
  void Function()? onProUnlocked;
  void Function(String message)? onError;
  void Function(bool pending)? onPending;

  Map<String, ProductDetails> products = {};

  /// Play Billing is Android-only; on web/iOS the paywall hides the button.
  static bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> init() async {
    if (!supported) return;
    _sub = _iap.purchaseStream.listen(_onPurchases, onError: (e) => onError?.call('$e'));
    if (!await _iap.isAvailable()) return;
    final res = await _iap.queryProductDetails(productIds);
    products = {for (final p in res.productDetails) p.id: p};
  }

  Future<void> buy(String productId) async {
    final product = products[productId];
    if (product == null) {
      onError?.call('الاشتراك غير متاح حالياً على جوجل بلاي. حاول لاحقاً.');
      return;
    }
    await _iap.buyNonConsumable(purchaseParam: PurchaseParam(productDetails: product));
  }

  Future<void> restore() async {
    if (!supported) return;
    await _iap.restorePurchases();
  }

  Future<void> _onPurchases(List<PurchaseDetails> purchases) async {
    for (final p in purchases) {
      var handled = true;
      switch (p.status) {
        case PurchaseStatus.pending:
          onPending?.call(true);
          handled = false;
          break;
        case PurchaseStatus.error:
          onPending?.call(false);
          onError?.call(p.error?.message ?? 'فشلت عملية الشراء');
          break;
        case PurchaseStatus.canceled:
          onPending?.call(false);
          break;
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          onPending?.call(false);
          final ok = await _verify(p);
          if (ok) {
            onProUnlocked?.call();
          } else {
            // Leave unacknowledged so it can be retried via restore.
            handled = false;
            onError?.call('تعذر تأكيد الاشتراك مع الخادم. جرّب "استعادة المشتريات" لاحقاً.');
          }
          break;
      }
      if (handled && p.pendingCompletePurchase) {
        await _iap.completePurchase(p);
      }
    }
  }

  Future<bool> _verify(PurchaseDetails p) async {
    try {
      final res = await Supabase.instance.client.functions.invoke('verify-play-purchase', body: {
        'productId': p.productID,
        'purchaseToken': p.verificationData.serverVerificationData,
      });
      return res.status == 200 && res.data is Map && res.data['active'] == true;
    } catch (_) {
      return false;
    }
  }

  void dispose() => _sub?.cancel();
}
