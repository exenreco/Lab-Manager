import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:lab_manager_mobile/purchases.dart';
import 'package:lab_manager_mobile/settings_page.dart';
import 'package:lab_manager_mobile/ui.dart';

class FakeBilling implements BillingBackend {
  FakeBilling([this.productId = removeAdsProductId]);
  final String productId;
  final stream = StreamController<List<PurchaseDetails>>.broadcast();
  bool connected = true, cached = false, owned = false, valid = true;
  bool failCheck = false, failComplete = false, foundProduct = true;
  int buys = 0, restores = 0, completed = 0, verified = 0;
  Completer<bool>? ownershipCheck;
  @override
  Stream<List<PurchaseDetails>> get updates => stream.stream;
  @override
  Future<bool> available() async => connected;
  @override
  Future<ProductDetails?> product() async => foundProduct
      ? ProductDetails(
          id: productId,
          title: 'Remove Ads',
          description: 'Permanent',
          price: r'$9.99',
          rawPrice: 9.99,
          currencyCode: 'USD',
        )
      : null;
  @override
  Future<bool> cachedOwnership() async => cached;
  @override
  Future<bool> currentOwnership() async {
    if (failCheck) throw StateError('offline');
    return ownershipCheck?.future ?? Future.value(owned);
  }

  @override
  Future<bool> verify(PurchaseDetails purchase) async {
    verified++;
    return valid;
  }

  @override
  Future<void> complete(PurchaseDetails purchase) async {
    if (failComplete) throw StateError('offline');
    completed++;
  }

  @override
  Future<bool> buy(ProductDetails product) async {
    buys++;
    return true;
  }

  @override
  Future<void> restore() async {
    restores++;
  }
}

PurchaseDetails event(
  PurchaseStatus status, {
  String product = removeAdsProductId,
}) =>
    PurchaseDetails(
        productID: product,
        purchaseID: '123',
        verificationData: PurchaseVerificationData(
          localVerificationData: '',
          serverVerificationData: '',
          source: 'fake',
        ),
        transactionDate: null,
        status: status,
      )
      ..pendingCompletePurchase =
          status == PurchaseStatus.purchased ||
          status == PurchaseStatus.restored;

Future<void> flush() => Future<void>.delayed(Duration.zero);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeBilling backend;
  late PurchasesController purchases;
  setUp(() {
    backend = FakeBilling();
    purchases = PurchasesController(() => backend);
  });
  tearDown(() async {
    purchases.dispose();
    await backend.stream.close();
  });

  test('Go Pro only unlocks from its verified StoreKit product', () async {
    final store = FakeBilling(goProProductId);
    final pro = PurchasesController(() => store, productId: goProProductId);
    addTearDown(() async {
      pro.dispose();
      await store.stream.close();
    });
    await pro.start();
    expect(pro.product?.id, goProProductId);
    await pro.buy();
    expect(store.buys, 1);
    store.stream.add([event(PurchaseStatus.purchased)]);
    await flush();
    expect(pro.owned, isFalse);
    expect(store.verified, 0);
    store.valid = false;
    store.stream.add([
      event(PurchaseStatus.purchased, product: goProProductId),
    ]);
    await flush();
    expect(pro.owned, isFalse);
    expect(store.completed, 0);
    store.valid = true;
    store.stream.add([
      event(PurchaseStatus.purchased, product: goProProductId),
    ]);
    await flush();
    expect(pro.owned, isTrue);
    expect(store.completed, 1);
    store.owned = true;
    await pro.restore();
    expect(pro.owned, isTrue);
    store.owned = false;
    await pro.refresh();
    expect(pro.owned, isFalse);
  });

  test(
    'Pending, canceled and failed purchases never grant or acknowledge',
    () async {
      await purchases.start();
      await purchases.buy();
      await purchases.buy();
      expect(backend.buys, 1);
      backend.stream.add([event(PurchaseStatus.pending)]);
      await flush();
      expect(purchases.pending, isTrue);
      expect(purchases.owned, isFalse);
      backend.stream.add([
        event(PurchaseStatus.canceled),
        event(PurchaseStatus.error),
      ]);
      await flush();
      expect(purchases.busy, isFalse);
      expect(purchases.owned, isFalse);
      expect(backend.verified, 0);
      expect(backend.completed, 0);
    },
  );
  test('Only verified Remove Ads purchases unlock and complete', () async {
    await purchases.start();
    backend.valid = false;
    backend.stream.add([event(PurchaseStatus.purchased)]);
    await flush();
    expect(purchases.owned, isFalse);
    expect(backend.completed, 0);
    expect(purchases.busy, isFalse);
    backend.valid = true;
    backend.stream.add([event(PurchaseStatus.purchased, product: 'unrelated')]);
    await flush();
    expect(purchases.owned, isFalse);
    backend.stream.add([event(PurchaseStatus.purchased)]);
    await flush();
    expect(purchases.owned, isTrue);
    expect(backend.completed, 1);
    await purchases.buy();
    expect(backend.buys, 0);
  });
  test(
    'Restore uses current store account and successful empty check revokes',
    () async {
      await purchases.start();
      backend.owned = true;
      await purchases.restore();
      expect(backend.restores, 1);
      expect(purchases.owned, isTrue);
      backend.failCheck = true;
      await purchases.refresh();
      expect(purchases.owned, isTrue);
      backend.failCheck = false;
      backend.owned = false;
      await purchases.refresh();
      expect(purchases.owned, isFalse);
    },
  );
  test('Verified offline cache survives temporary store outage', () async {
    backend.cached = true;
    backend.connected = false;
    await purchases.start();
    expect(purchases.owned, isTrue);
    expect(purchases.available, isFalse);
    expect(purchases.busy, isFalse);
  });
  test('Fresh purchase wins over a stale concurrent ownership query', () async {
    await purchases.start();
    backend.ownershipCheck = Completer<bool>();
    final refresh = purchases.refresh();
    await flush();
    backend.stream.add([event(PurchaseStatus.purchased)]);
    await flush();
    backend.ownershipCheck!.complete(false);
    await refresh;
    expect(purchases.owned, isTrue);
  });
  test(
    'Acknowledgement failure retains delivered purchase for retry',
    () async {
      await purchases.start();
      backend.failComplete = true;
      backend.stream.add([event(PurchaseStatus.purchased)]);
      await flush();
      expect(purchases.owned, isTrue);
      expect(purchases.busy, isFalse);
      backend.failComplete = false;
      backend.stream.add([event(PurchaseStatus.purchased)]);
      await flush();
      expect(backend.completed, 1);
    },
  );
  testWidgets(
    'Purchase panel fits phone and uses store price and owned state',
    (tester) async {
      await purchases.start();
      tester.view.physicalSize =
          const bool.fromEnvironment('LAB_MANAGER_CAPTURE_REVIEW')
          ? const Size(390, 844)
          : const Size(320, 700);
      tester.view.devicePixelRatio = 1;
      final reviewImage = GlobalKey();
      var theme = appTheme();
      if (const bool.fromEnvironment('LAB_MANAGER_CAPTURE_REVIEW')) {
        await tester.runAsync(() async {
          final bytes = await File(
            const String.fromEnvironment('LAB_MANAGER_REVIEW_FONT'),
          ).readAsBytes();
          final loader = FontLoader('LabReview')
            ..addFont(Future.value(ByteData.sublistView(bytes)));
          await loader.load();
        });
        theme = theme.copyWith(
          textTheme: theme.textTheme.apply(fontFamily: 'LabReview'),
          primaryTextTheme: theme.primaryTextTheme.apply(
            fontFamily: 'LabReview',
          ),
        );
      }
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: RepaintBoundary(
            key: reviewImage,
            child: Scaffold(
              appBar: AppBar(title: const Text('Settings')),
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: PurchaseSettings(controller: purchases),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(r'Remove ads · $9.99'), findsOneWidget);
      expect(find.text('Restore purchases'), findsOneWidget);
      expect(tester.takeException(), isNull);
      if (const bool.fromEnvironment('LAB_MANAGER_CAPTURE_REVIEW')) {
        await tester.runAsync(() async {
          final boundary =
              reviewImage.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 3);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File('../dist/mobile/remove-ads-review.png')
              .writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
      await tester.runAsync(() async {
        backend.stream.add([event(PurchaseStatus.purchased)]);
        await flush();
      });
      await tester.pumpAndSettle();
      expect(find.text('Ads removed'), findsOneWidget);
      expect(find.text(r'Remove ads · $9.99'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
