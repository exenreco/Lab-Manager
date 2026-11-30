import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lab_manager_mobile/ads.dart';

class FakeAdsPrivacy implements AdsPrivacyBackend {
  final calls = <String>[];
  bool allowed = false, fail = false;
  @override
  Future<void> updateConsent() async {
    calls.add('update');
    if (fail) throw StateError('offline');
  }

  @override
  Future<void> collectConsent() async {
    calls.add('form');
  }

  @override
  Future<bool> canRequestAds() async {
    calls.add('allowed');
    return allowed;
  }

  @override
  Future<bool> needsPrivacyOptions() async => true;
  @override
  Future<void> showPrivacyOptions() async {
    calls.add('options');
    allowed = false;
  }

  @override
  Future<void> initialize() async {
    calls.add('initialize');
  }
}

void main() {
  test(
    'Consent is checked before initialization and only once per launch',
    () async {
      final backend = FakeAdsPrivacy()..allowed = true;
      final ads = AdsController(backend);
      await Future.wait([ads.start(), ads.start()]);
      expect(backend.calls, ['update', 'form', 'allowed', 'initialize']);
      expect(ads.ready, isTrue);
      await ads.changePrivacyOptions();
      expect(ads.ready, isFalse);
      expect(ads.busy, isFalse);
      expect(backend.calls.where((c) => c == 'initialize').length, 1);
      ads.dispose();
    },
  );

  test('Denied or failed consent cannot initialize advertising', () async {
    for (final fail in [false, true]) {
      final backend = FakeAdsPrivacy()..fail = fail;
      final ads = AdsController(backend);
      await ads.start();
      expect(ads.ready, isFalse);
      expect(backend.calls, isNot(contains('initialize')));
      expect(ads.privacyOptionsRequired, isTrue);
      ads.dispose();
    }
  });

  test('Preview units are separate from the supplied production units', () {
    expect(
      bannerUnitId(TargetPlatform.android, live: true),
      'ca-app-pub-9696662815161119/1294198429',
    );
    expect(
      bannerUnitId(TargetPlatform.iOS, live: true),
      'ca-app-pub-9696662815161119/3807012828',
    );
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      expect(
        bannerUnitId(platform, live: false),
        startsWith('ca-app-pub-3940256099942544/'),
      );
    }
    expect(bannerUnitId(TargetPlatform.windows, live: true), isEmpty);
  });
}
