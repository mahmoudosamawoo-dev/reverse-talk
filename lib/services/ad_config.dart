import 'dart:io';

/// Every ID and link that changes between test and production lives here.
///
/// The ad unit IDs below are production units for Android (from user input)
/// and test units for iOS (not yet provided). Replace iOS IDs before iOS release.
/// Also replace the app IDs in ios/Runner/Info.plist (GADApplicationIdentifier)
/// and android/app/src/main/AndroidManifest.xml (APPLICATION_ID).
class AdConfig {
  static String get interstitial => Platform.isIOS
      ? 'ca-app-pub-3940256099942544/4411468910' // iOS test
      : 'ca-app-pub-6052771443519576/4227470214'; // Android production

  static String get rewarded => Platform.isIOS
      ? 'ca-app-pub-3940256099942544/1712485313' // iOS test
      : 'ca-app-pub-6052771443519576/9771888047'; // Android production

  /// Non-consumable product. Create it with this exact ID in
  /// App Store Connect and Google Play Console.
  static const proProductId = 'reverse_talk_pro';
}

/// Public links. Empty means "not published yet" and the UI hides them.
class Links {
  static const privacyPolicy = '';
  static const store = '';
}
