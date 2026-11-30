import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Debug builds and explicitly marked release previews use Google test units.
String bannerUnitId(TargetPlatform platform, {required bool live}) {
  return switch (platform) {
    TargetPlatform.android =>
      live
          ? 'ca-app-pub-9696662815161119/1294198429'
          : 'ca-app-pub-3940256099942544/9214589741',
    TargetPlatform.iOS =>
      live
          ? 'ca-app-pub-9696662815161119/3807012828'
          : 'ca-app-pub-3940256099942544/2435281174',
    _ => '',
  };
}

abstract class AdsPrivacyBackend {
  Future<void> updateConsent();
  Future<void> collectConsent();
  Future<bool> canRequestAds();
  Future<bool> needsPrivacyOptions();
  Future<void> showPrivacyOptions();
  Future<void> initialize();
}

class GoogleAdsPrivacy implements AdsPrivacyBackend {
  @override
  Future<void> updateConsent() {
    final done = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () {
        if (!done.isCompleted) done.complete();
      },
      (error) {
        if (!done.isCompleted) done.completeError(error);
      },
    );
    return done.future.timeout(const Duration(seconds: 20));
  }

  Future<void> _form(
    Future<void> Function(void Function(FormError?)) show,
  ) async {
    final done = Completer<FormError?>();
    await show((error) {
      if (!done.isCompleted) done.complete(error);
    });
    final error = await done.future;
    if (error != null) {
      throw StateError('Advertising consent form unavailable.');
    }
  }

  @override
  Future<void> collectConsent() =>
      _form(ConsentForm.loadAndShowConsentFormIfRequired);
  @override
  Future<void> showPrivacyOptions() =>
      _form(ConsentForm.showPrivacyOptionsForm);
  @override
  Future<bool> canRequestAds() => ConsentInformation.instance.canRequestAds();
  @override
  Future<bool> needsPrivacyOptions() async =>
      await ConsentInformation.instance.getPrivacyOptionsRequirementStatus() ==
      PrivacyOptionsRequirementStatus.required;
  @override
  Future<void> initialize() async {
    await MobileAds.instance.initialize();
  }
}

class AdsController extends ChangeNotifier {
  static final instance = AdsController(GoogleAdsPrivacy());
  final AdsPrivacyBackend backend;
  bool ready = false, privacyOptionsRequired = false, busy = false;
  String status = 'Advertising has not started.';
  int requestVersion = 0;
  bool _initialized = false;
  bool removed = false;
  Future<void>? _startup;
  AdsController(this.backend);
  static bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> start() => removed ? Future.value() : (_startup ??= _start());
  void setRemoved(bool value) {
    if (removed == value) return;
    removed = value;
    requestVersion++;
    ready = false;
    if (!value) _startup = null;
    notifyListeners();
    if (!value && !busy) unawaited(start());
  }

  Future<void> retry() async {
    if (busy) return;
    requestVersion++;
    ready = false;
    _startup = null;
    notifyListeners();
    await start();
  }

  void reportBannerFailure() {
    status = 'Ad unavailable. Check your internet connection or network filtering, then retry.';
    notifyListeners();
  }

  Future<void> _start() async {
    busy = true;
    status = 'Checking advertising privacy and connectivity…';
    notifyListeners();
    try {
      await backend.updateConsent();
      if (removed) return;
      await backend.collectConsent();
      if (removed) return;
      await _refresh();
    } catch (_) {
      // Ask UMP itself whether an existing consent decision permits requests.
      // Never infer permission from an app-maintained consent cache.
      ready = false;
      try {
        await _refresh();
      } catch (_) {
        ready = false;
      }
      if (!ready) {
        status =
            'Ads unavailable: the advertising privacy check could not complete. '
            'Check your internet connection or network filtering, then retry.';
      }
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> _refresh() async {
    privacyOptionsRequired = await backend.needsPrivacyOptions();
    final allowed = await backend.canRequestAds();
    if (removed) {
      ready = false;
      return;
    }
    if (allowed && !_initialized) {
      await backend.initialize();
      _initialized = true;
    }
    ready = allowed && _initialized && !removed;
    status = ready
        ? 'Advertising is ready.'
        : 'Waiting for advertising privacy permission.';
    notifyListeners();
  }

  Future<void> changePrivacyOptions() async {
    if (busy) return;
    requestVersion++;
    busy = true;
    ready = false;
    notifyListeners();
    try {
      await backend.showPrivacyOptions();
      await _refresh();
    } finally {
      busy = false;
      notifyListeners();
    }
  }
}

/// Dedicated, non-overlapping slot, with no inventory or SSH data in requests.
class AppBanner extends StatelessWidget {
  const AppBanner({super.key});
  @override
  Widget build(BuildContext context) {
    if (!AdsController.supported) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: AdsController.instance,
      builder: (context, _) {
        if (!AdsController.instance.ready ||
            MediaQuery.viewInsetsOf(context).bottom > 0) {
          return const SizedBox.shrink();
        }
        return LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth.clamp(0, 728).floor();
            if (width <= 0) return const SizedBox.shrink();
            return _AdaptiveBanner(
              key: ValueKey((width, AdsController.instance.requestVersion)),
              width: width,
            );
          },
        );
      },
    );
  }
}

class _AdaptiveBanner extends StatefulWidget {
  final int width;
  const _AdaptiveBanner({super.key, required this.width});
  @override
  State<_AdaptiveBanner> createState() => _AdaptiveBannerState();
}

class _AdaptiveBannerState extends State<_AdaptiveBanner>
    with WidgetsBindingObserver {
  BannerAd? _ad;
  AdSize? _size;
  Timer? _loadTimeout;
  bool _loaded = false, _failed = false;
  int _generation = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_load());
  }

  Future<void> _load() async {
    final generation = ++_generation;
    try {
      final size = await AdSize.getLargeAnchoredAdaptiveBannerAdSize(
        widget.width,
      );
      if (!mounted || generation != _generation) return;
      if (size == null || size.width > widget.width) {
        setState(() => _failed = true);
        return;
      }
      setState(() => _size = size);
      final ad = BannerAd(
        size: size,
        adUnitId: bannerUnitId(
          defaultTargetPlatform,
          live:
              kReleaseMode &&
              !const bool.fromEnvironment('LAB_MANAGER_TEST_ADS'),
        ),
        request: const AdRequest(nonPersonalizedAds: true),
        listener: BannerAdListener(
          onAdLoaded: (ad) {
            if (!mounted || generation != _generation) {
              ad.dispose();
              return;
            }
            _loadTimeout?.cancel();
            setState(() => _loaded = true);
          },
          onAdFailedToLoad: (ad, error) {
            ad.dispose();
            if (mounted && generation == _generation) {
              _loadTimeout?.cancel();
              _ad = null;
              setState(() => _failed = true);
              AdsController.instance.reportBannerFailure();
            }
          },
        ),
      );
      _ad = ad;
      _loadTimeout = Timer(const Duration(seconds: 20), () {
        if (!mounted || generation != _generation || _loaded) return;
        _generation++;
        _ad = null;
        ad.dispose();
        setState(() => _failed = true);
        AdsController.instance.reportBannerFailure();
      });
      await ad.load();
    } catch (_) {
      if (mounted && generation == _generation) {
        _loadTimeout?.cancel();
        _ad?.dispose();
        _ad = null;
        setState(() => _failed = true);
        AdsController.instance.reportBannerFailure();
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _loadTimeout?.cancel();
      _generation++;
      final ad = _ad;
      setState(() {
        _ad = null;
        _loaded = false;
      });
      // Remove the platform view before releasing its native ad.
      WidgetsBinding.instance.addPostFrameCallback((_) => ad?.dispose());
    } else if (_ad == null) {
      setState(() => _failed = false);
      unawaited(_load());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _generation++;
    _loadTimeout?.cancel();
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed || !_loaded) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: SizedBox(
        height: (_size?.height ?? 90) + 18.0,
        child: _loaded && _ad != null && _size != null
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    'Advertisement',
                    style: TextStyle(fontSize: 10, color: Colors.grey),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    width: _size!.width.toDouble(),
                    height: _size!.height.toDouble(),
                    child: AdWidget(ad: _ad!),
                  ),
                ],
              )
            : const SizedBox.shrink(),
      ),
    );
  }
}
