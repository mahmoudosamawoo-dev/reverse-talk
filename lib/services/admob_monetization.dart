import 'dart:async';
import 'dart:io';

import 'package:app_tracking_transparency/app_tracking_transparency.dart';
import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import 'ad_config.dart';
import 'monetization.dart';

/// Real ads (Google AdMob) and the real store (StoreKit / Play Billing).
class AdMobMonetization extends Monetization {
  AdMobMonetization(super.prefs);

  final _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _purchases;
  ProductDetails? _product;
  InterstitialAd? _interstitial;
  RewardedAd? _rewarded;
  BannerAd? _banner;
  bool _bannerLoaded = false;
  bool _adsReady = false;
  bool _started = false;

  @override
  String? get proPrice => _product?.price;

  @override
  Future<void> start() async {
    if (_started) return;
    _started = true;
    try {
      _purchases = _iap.purchaseStream.listen(_onPurchases, onError: (_) {});
      unawaited(_loadProduct());

      await _gatherConsent();
      if (Platform.isIOS &&
          await AppTrackingTransparency.trackingAuthorizationStatus ==
              TrackingStatus.notDetermined) {
        await AppTrackingTransparency.requestTrackingAuthorization();
      }
      if (!await ConsentInformation.instance.canRequestAds()) return;
      await MobileAds.instance.initialize();
      _adsReady = true;
      if (!isPro) {
        _loadInterstitial();
        _loadBanner();
      }
      _loadRewarded();
    } catch (_) {
      // No ads is better than a crash; the game works either way.
    }
  }

  /// Google's consent form. It only appears where the law needs it (EEA, UK).
  Future<void> _gatherConsent() {
    final done = Completer<void>();
    void finish([_]) {
      if (!done.isCompleted) done.complete();
    }

    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () => ConsentForm.loadAndShowConsentFormIfRequired(finish),
      finish,
    );
    return done.future;
  }

  // -------------------------------------------------------------------- ads

  void _loadInterstitial() {
    InterstitialAd.load(
      adUnitId: AdConfig.interstitial,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) => _interstitial = ad,
        onAdFailedToLoad: (_) => _interstitial = null,
      ),
    );
  }

  void _loadRewarded() {
    RewardedAd.load(
      adUnitId: AdConfig.rewarded,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) => _rewarded = ad,
        onAdFailedToLoad: (_) => _rewarded = null,
      ),
    );
  }

  void _loadBanner() {
    _banner = BannerAd(
      adUnitId: AdConfig.banner,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          _bannerLoaded = true;
          notifyListeners();
        },
        onAdFailedToLoad: (ad, _) {
          ad.dispose();
          _banner = null;
          _bannerLoaded = false;
        },
      ),
    )..load();
  }

  @override
  Widget? banner() {
    final ad = _banner;
    if (isPro || ad == null || !_bannerLoaded) return null;
    return SizedBox(
      width: ad.size.width.toDouble(),
      height: ad.size.height.toDouble(),
      child: AdWidget(ad: ad),
    );
  }

  /// Disposes the ad and completes [closed] when it is dismissed or fails.
  FullScreenContentCallback<T> _until<T extends Ad>(Completer<void> closed) {
    void end(T ad) {
      ad.dispose();
      if (!closed.isCompleted) closed.complete();
    }

    return FullScreenContentCallback<T>(
      onAdDismissedFullScreenContent: end,
      onAdFailedToShowFullScreenContent: (ad, _) => end(ad),
    );
  }

  @override
  Future<void> showInterstitial() async {
    final ad = _interstitial;
    _interstitial = null;
    if (ad == null) {
      if (_adsReady && !isPro) _loadInterstitial();
      return;
    }
    final closed = Completer<void>();
    ad.fullScreenContentCallback = _until<InterstitialAd>(closed);
    try {
      await ad.show();
      await closed.future;
    } catch (_) {
      ad.dispose();
    }
    if (!isPro) _loadInterstitial();
  }

  @override
  Future<bool> showRewarded() async {
    final ad = _rewarded;
    _rewarded = null;
    if (ad == null) {
      if (_adsReady) _loadRewarded();
      return false;
    }
    var earned = false;
    final closed = Completer<void>();
    ad.fullScreenContentCallback = _until<RewardedAd>(closed);
    try {
      await ad.show(onUserEarnedReward: (_, _) => earned = true);
      await closed.future;
    } catch (_) {
      ad.dispose();
    }
    _loadRewarded();
    return earned;
  }

  // ------------------------------------------------------------------ store

  Future<void> _loadProduct() async {
    try {
      if (!await _iap.isAvailable()) return;
      final r = await _iap.queryProductDetails({AdConfig.proProductId});
      if (r.productDetails.isEmpty) return;
      _product = r.productDetails.first;
      notifyListeners();
    } catch (_) {}
  }

  @override
  Future<bool> buyPro() async {
    if (_product == null) await _loadProduct();
    final product = _product;
    if (product == null) return false;
    try {
      return await _iap.buyNonConsumable(
        purchaseParam: PurchaseParam(productDetails: product),
      );
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> restore() async {
    try {
      await _iap.restorePurchases();
    } catch (_) {}
  }

  Future<void> _onPurchases(List<PurchaseDetails> list) async {
    for (final p in list) {
      final ok =
          p.status == PurchaseStatus.purchased ||
          p.status == PurchaseStatus.restored;
      if (ok && p.productID == AdConfig.proProductId) {
        await grantPro();
        _interstitial?.dispose();
        _interstitial = null;
        _banner?.dispose();
        _banner = null;
        _bannerLoaded = false;
      }
      if (p.pendingCompletePurchase) await _iap.completePurchase(p);
    }
  }

  @override
  void dispose() {
    _purchases?.cancel();
    _interstitial?.dispose();
    _rewarded?.dispose();
    _banner?.dispose();
    super.dispose();
  }
}
