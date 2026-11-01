import 'dart:io';

/// Every ID and link that changes between test and production lives here.
///
/// All ad unit IDs below are now production units (from user input).
/// Also updated in ios/Runner/Info.plist (GADApplicationIdentifier) and
/// android/app/src/main/AndroidManifest.xml (APPLICATION_ID).
class AdConfig {
  static String get interstitial => Platform.isIOS
      ? 'ca-app-pub-6052771443519576/7145724706' // iOS production
      : 'ca-app-pub-6052771443519576/4227470214'; // Android production

  static String get rewarded => Platform.isIOS
      ? 'ca-app-pub-6052771443519576/6133567924' // iOS production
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
