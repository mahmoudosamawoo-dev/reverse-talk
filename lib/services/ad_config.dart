import 'dart:io';

/// Every ID and link that changes between test and production lives here.
///
/// The ad unit IDs below are Google's public TEST units. Replace them with
/// your own AdMob units before release, and also replace the app IDs in
/// ios/Runner/Info.plist (GADApplicationIdentifier) and
/// android/app/src/main/AndroidManifest.xml (APPLICATION_ID).
class AdConfig {
  static String get interstitial => Platform.isIOS
      ? 'ca-app-pub-3940256099942544/4411468910'
      : 'ca-app-pub-3940256099942544/1033173712';

  static String get rewarded => Platform.isIOS
      ? 'ca-app-pub-3940256099942544/1712485313'
      : 'ca-app-pub-3940256099942544/5224354917';

  /// Non-consumable product. Create it with this exact ID in
  /// App Store Connect and Google Play Console.
  static const proProductId = 'reverse_talk_pro';
}

/// Public links. Empty means "not published yet" and the UI hides them.
class Links {
  static const privacyPolicy = '';
  static const store = '';
}
