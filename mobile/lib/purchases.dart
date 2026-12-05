import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_storekit/store_kit_2_wrappers.dart';

const removeAdsProductId = 'com.exenreco.labmanager.remove_ads';
const goProProductId = 'com.exenreco.labmanager.go_pro';

bool get supportsGoPro =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.android);

abstract class BillingBackend {
  Stream<List<PurchaseDetails>> get updates;
  Future<bool> available();
  Future<ProductDetails?> product();
  Future<bool> cachedOwnership();
  Future<bool> currentOwnership();
  Future<bool> verify(PurchaseDetails purchase);
  Future<void> complete(PurchaseDetails purchase);
  Future<bool> buy(ProductDetails product);
  Future<void> restore();
}

/// Store-account entitlement, deliberately independent of local user backups.
/// Android verifies Play's signed JSON with the app's public licensing key.
/// iOS reads only StoreKit 2's native verified, current entitlements.
class NativeBilling implements BillingBackend {
  NativeBilling([this.productId = removeAdsProductId]);

  final String productId;
  final InAppPurchase store = InAppPurchase.instance;
  static const channel = MethodChannel('lab_manager/purchases');
  String get cacheKey => productId == goProProductId
      ? 'lab_manager.play.go_pro.signed.v1'
      : 'lab_manager.play.remove_ads.signed.v1';
  static const secure = FlutterSecureStorage();
  bool get android => defaultTargetPlatform == TargetPlatform.android;
  @override
  Stream<List<PurchaseDetails>> get updates => store.purchaseStream;
  @override
  Future<bool> available() => store.isAvailable();
  @override
  Future<ProductDetails?> product() async {
    final response = await store.queryProductDetails({productId});
    if (response.error != null) throw StateError('Store products unavailable.');
    return response.productDetails.where((p) => p.id == productId).firstOrNull;
  }

  Future<bool> _verifyPlay(String data, String signature) async =>
      await channel.invokeMethod<bool>('verifyPlayPurchase', {
        'productId': productId,
        'data': data,
        'signature': signature,
      }) ==
      true;

  @override
  Future<bool> cachedOwnership() async {
    if (!android) return _appleOwned();
    final cached = await secure.read(key: cacheKey);
    if (cached == null) return false;
    try {
      final receipt = jsonDecode(cached) as Map<String, dynamic>;
      return await _verifyPlay(
        receipt['data'] as String,
        receipt['signature'] as String,
      );
    } catch (_) {
      return false;
    }
  }

  Future<bool> _appleOwned({String? purchaseId}) async {
    final transactions = await SK2Transaction.currentEntitlements();
    return transactions.any(
      (t) =>
          t.productId == productId &&
          (purchaseId == null || t.id == purchaseId),
    );
  }

  @override
  Future<bool> verify(PurchaseDetails purchase) async {
    if (purchase.productID != productId ||
        (purchase.status != PurchaseStatus.purchased &&
            purchase.status != PurchaseStatus.restored)) {
      return false;
    }
    if (!android) return _appleOwned(purchaseId: purchase.purchaseID);
    if (purchase is! GooglePlayPurchaseDetails) return false;
    final native = purchase.billingClientPurchase;
    final valid = await _verifyPlay(native.originalJson, native.signature);
    if (valid) {
      await secure.write(
        key: cacheKey,
        value: jsonEncode({
          'data': native.originalJson,
          'signature': native.signature,
        }),
      );
    }
    return valid;
  }

  @override
  Future<bool> currentOwnership() async {
    if (!android) return _appleOwned();
    final response = await store
        .getPlatformAddition<InAppPurchaseAndroidPlatformAddition>()
        .queryPastPurchases();
    if (response.error != null) {
      throw StateError('Ownership check unavailable.');
    }
    for (final purchase in response.pastPurchases) {
      if (purchase.productID == productId && await verify(purchase)) {
        if (purchase.pendingCompletePurchase) {
          try {
            await complete(purchase);
          } catch (_) {
            // Delivery remains valid; the next ownership query retries acknowledgement.
          }
        }
        return true;
      }
    }
    // A successful empty store response removes a refunded/revoked entitlement.
    await secure.delete(key: cacheKey);
    return false;
  }

  @override
  Future<void> complete(PurchaseDetails purchase) =>
      store.completePurchase(purchase);
  @override
  Future<bool> buy(ProductDetails product) => store.buyNonConsumable(
    purchaseParam: PurchaseParam(productDetails: product),
  );
  @override
  Future<void> restore() => store.restorePurchases();
}

class PurchasesController extends ChangeNotifier with WidgetsBindingObserver {
  static final instance = PurchasesController(NativeBilling.new);
  static final goPro = PurchasesController(
    () => NativeBilling(goProProductId),
    productId: goProProductId,
  );
  final BillingBackend Function() createBackend;
  final String productId;
  bool get isProProduct => productId == goProProductId;
  String get productName => isProProduct ? 'Go Pro' : 'Remove Ads';
  String get _ownedMessage =>
      isProProduct ? 'Go Pro is active.' : 'Ads are removed.';
  late final BillingBackend backend = createBackend();
  PurchasesController(
    this.createBackend, {
    this.productId = removeAdsProductId,
  });
  bool owned = false, available = false, loading = false;
  bool purchasing = false, restoring = false, pending = false;
  ProductDetails? product;
  late String status = 'Connect to the store to check $productName.';
  StreamSubscription<List<PurchaseDetails>>? _subscription;
  Future<void>? _startup;
  Future<void> _events = Future.value();
  bool _disposed = false;
  int _revision = 0;
  bool get busy => loading || purchasing || restoring || pending;
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> start() => _startup ??= _start();
  Future<void> _start() async {
    WidgetsBinding.instance.addObserver(this);
    _subscription = backend.updates.listen(
      (updates) {
        _events = _events.then((_) => _handle(updates));
      },
      onError: (Object _) {
        purchasing = pending = false;
        status = 'The store connection was interrupted. Please try again.';
        _notify();
      },
    );
    try {
      final revision = _revision;
      final cached = await backend.cachedOwnership().timeout(
        const Duration(seconds: 10),
      );
      if (revision == _revision && !_disposed) owned = cached;
    } catch (_) {
      /* No trusted cache. */
    }
    _notify();
    await refresh();
  }

  Future<void> refresh() async {
    if (loading || _disposed) return;
    loading = true;
    _notify();
    try {
      available = await backend.available().timeout(
        const Duration(seconds: 15),
      );
      if (!available) {
        status = owned
            ? _ownedMessage
            : 'Store unavailable. Try again from a store-installed build.';
        return;
      }
      final revision = _revision;
      final current = await backend.currentOwnership().timeout(
        const Duration(seconds: 20),
      );
      if (revision == _revision && !_disposed) owned = current;
      product = await backend.product().timeout(const Duration(seconds: 15));
      status = owned
          ? _ownedMessage
          : product == null
          ? '$productName is not yet available in this store.'
          : 'One-time purchase. No subscription.';
    } catch (_) {
      status = owned
          ? '$_ownedMessage Store check unavailable.'
          : 'Unable to check the store. Please try again.';
    } finally {
      loading = false;
      _notify();
    }
  }

  Future<void> buy() async {
    if (busy || owned || !available || product == null) return;
    purchasing = true;
    status = 'Complete your purchase in the store…';
    _notify();
    try {
      if (!await backend.buy(product!)) {
        purchasing = false;
        status = 'The store could not start the purchase. Please try again.';
      }
    } catch (_) {
      purchasing = false;
      status = 'Unable to start the purchase. Please try again.';
    }
    _notify();
  }

  Future<void> restore() async {
    if (busy || !available) return;
    restoring = true;
    status = 'Restoring purchases…';
    _notify();
    try {
      await backend.restore().timeout(const Duration(seconds: 30));
      await _events;
      final revision = _revision;
      final current = await backend.currentOwnership().timeout(
        const Duration(seconds: 20),
      );
      if (revision == _revision) owned = current;
      status = owned
          ? 'Purchase restored. $_ownedMessage'
          : 'No $productName purchase was found for this store account.';
    } catch (_) {
      status =
          'Restore could not complete. Check your store account and try again.';
    } finally {
      restoring = false;
      _notify();
    }
  }

  Future<void> _handle(List<PurchaseDetails> updates) async {
    for (final purchase in updates) {
      if (_disposed || purchase.productID != productId) continue;
      switch (purchase.status) {
        case PurchaseStatus.pending:
          purchasing = false;
          pending = true;
          status =
              'Purchase pending. Access changes after payment is approved.';
        case PurchaseStatus.canceled:
          purchasing = pending = false;
          status = 'Purchase canceled. You have not been charged.';
        case PurchaseStatus.error:
          purchasing = pending = false;
          status = 'The purchase could not complete. Please try again or restore purchases.';
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          try {
            if (!await backend.verify(purchase)) {
              // Never grant or acknowledge an unverified purchase.
              throw StateError('Unverified purchase');
            }
            if (_disposed) return;
            owned = true;
            _revision++;
            _notify();
            if (purchase.pendingCompletePurchase) {
              await backend.complete(purchase);
            }
            status = '$_ownedMessage Thank you!';
          } catch (_) {
            status = owned
                ? '$_ownedMessage Purchase confirmation will retry when the store reconnects.'
                : 'Purchase verification unavailable. Try Restore purchases.';
          } finally {
            purchasing = pending = false;
          }
      }
      _notify();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(refresh());
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _subscription?.cancel();
    super.dispose();
  }
}
