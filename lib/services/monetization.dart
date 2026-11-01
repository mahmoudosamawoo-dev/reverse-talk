import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/phrase_packs.dart';

/// Ads, the one-time Pro purchase, and timed pack unlocks.
///
/// The rules live here so they can be tested without the ad or store SDKs.
/// The device implementation is AdMobMonetization; tests use a fake.
abstract class Monetization extends ChangeNotifier {
  Monetization(this.prefs, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final SharedPreferences prefs;
  final DateTime Function() _now;

  static const proKey = 'pro';
  static const adEveryRounds = 2;
  static const roundsKey = 'ad_rounds';
  static const rewardedUnlock = Duration(hours: 1);

  bool get isPro => prefs.getBool(proKey) ?? false;

  Future<void> grantPro() async {
    await prefs.setBool(proKey, true);
    notifyListeners();
  }

  /// Time left on a pack unlocked by a rewarded ad, or null.
  Duration? unlockLeft(String packId) {
    final until = prefs.getInt('unlock_$packId');
    if (until == null) return null;
    final left = DateTime.fromMillisecondsSinceEpoch(until).difference(_now());
    return left > Duration.zero ? left : null;
  }

  bool isUnlocked(PhrasePack pack) =>
      !pack.isPremium || isPro || unlockLeft(pack.id) != null;

  /// Call when the player leaves a finished round. Free players see an
  /// interstitial after every [adEveryRounds] rounds, never mid-round.
  Future<void> roundFinished() async {
    if (isPro) return;
    // Saved, so short sessions still add up across app launches.
    final rounds = (prefs.getInt(roundsKey) ?? 0) + 1;
    await prefs.setInt(roundsKey, rounds);
    if (rounds % adEveryRounds == 0) await showInterstitial();
  }

  /// Shows a rewarded ad; on reward, unlocks [packId] for an hour.
  Future<bool> unlockWithAd(String packId) async {
    if (!await showRewarded()) return false;
    await prefs.setInt(
      'unlock_$packId',
      _now().add(rewardedUnlock).millisecondsSinceEpoch,
    );
    notifyListeners();
    return true;
  }

  // ------------------------------------------------- platform-specific part

  /// Banner for the result screen, or null (Pro, not loaded, or no ads).
  Widget? banner() => null;

  /// Localized Pro price from the store, null until it loads.
  String? get proPrice;

  /// Consent, tracking prompt, SDK init, store listener. Must never throw.
  Future<void> start();

  /// Completes when the ad is closed, or at once if none is ready.
  @protected
  Future<void> showInterstitial();

  /// True only if the player watched to the reward.
  @protected
  Future<bool> showRewarded();

  /// True if the store purchase sheet opened. The result arrives later
  /// through the purchase stream and ends in [grantPro].
  Future<bool> buyPro();

  Future<void> restore();
}
