import 'dart:io';

import 'package:flutter/foundation.dart';

/// Every ID and link that changes between test and production lives here.
///
/// Release builds use the production AdMob units below. The app IDs live in
/// ios/Runner/Info.plist (GADApplicationIdentifier) and
/// android/app/src/main/AndroidManifest.xml (APPLICATION_ID).
class AdConfig {
  /// Debug builds always load Google's test units, so tapping ads while
  /// developing can't get the AdMob account flagged for invalid traffic.
  static String get interstitial => kDebugMode
      ? (Platform.isIOS
            ? 'ca-app-pub-3940256099942544/4411468910'
            : 'ca-app-pub-3940256099942544/1033173712')
      : Platform.isIOS
      ? 'ca-app-pub-6052771443519576/7145724706' // iOS production
      : 'ca-app-pub-6052771443519576/4227470214'; // Android production

  static String get rewarded => kDebugMode
      ? (Platform.isIOS
            ? 'ca-app-pub-3940256099942544/1712485313'
            : 'ca-app-pub-3940256099942544/5224354917')
      : Platform.isIOS
      ? 'ca-app-pub-6052771443519576/6133567924' // iOS production
      : 'ca-app-pub-6052771443519576/9771888047'; // Android production

  static String get banner => kDebugMode
      ? (Platform.isIOS
            ? 'ca-app-pub-3940256099942544/2934735716'
            : 'ca-app-pub-3940256099942544/6300978111')
      : Platform.isIOS
      ? 'ca-app-pub-6052771443519576/8307597284' // iOS production
      : 'ca-app-pub-6052771443519576/3348456633'; // Android production

  /// Non-consumable product. Create it with this exact ID in
  /// App Store Connect and Google Play Console.
  static const proProductId = 'reverse_talk_pro';
}

/// Public links. Empty means "not published yet" and the UI hides them.
class Links {
  static const privacyPolicy = 'https://reversetalk-privacy.web.app';
  static const store = '';
}
