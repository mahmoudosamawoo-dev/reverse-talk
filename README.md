# Reverse Talk

A fun and interactive voice game where you record a phrase, listen to it reversed, and try to imitate the reversed version. Get scored on how accurately you match the reversed audio.

## Features

- 📱 **5 Phrase Packs:**
  - Everyday phrases (free)
  - Egyptian Movies (Pro)
  - Proverbs (Pro)
  - Tongue Twisters (Pro)
  - Songs (Pro)

- 🎙️ **5 Voice Effects (Pro):**
  - Robot
  - Chipmunk
  - Deep
  - Echo
  - Slow-Mo

- 🎮 **Gameplay:**
  - Record your own phrases
  - Listen to them reversed
  - Imitate and get scored (0-100%)
  - Share riddles with friends

- 💰 **Monetization:**
  - Free: Ad-supported (interstitial + banner)
  - Pro: One-time $2.99 purchase (no ads, all packs, effects)

- 🌍 **Languages:**
  - English
  - Arabic (العربية)

## Tech Stack

- **Frontend:** Flutter 3.x
- **Backend:** None (local audio processing)
- **Monetization:** Google Mobile Ads (AdMob), In-App Purchase (StoreKit 2 / Google Play Billing)
- **Audio:** `record` package (recording) + custom WAV manipulation (reversal, effects)
- **Analytics:** Firebase (optional)

## Building

### Prerequisites

- Flutter SDK 3.x
- Android SDK 35+ (for Android builds)
- Xcode 27+ (for iOS builds)
- Java 21+ (for Android builds)

### iOS

```bash
flutter build ipa --release
```

Requires:
- Apple Developer Account
- Provisioning profiles configured in Xcode
- Code signing certificate

### Android

```bash
flutter build appbundle --release
# or
flutter build apk --release
```

Requires:
- Android signing key (`android/key.properties`)
- Example:
  ```
  storeFile=/path/to/reversetalk-upload.jks
  storePassword=<keystore_password>
  keyAlias=upload
  keyPassword=<key_password>
  ```

## Project Structure

```
lib/
├── main.dart                 # App entry, routing, theme
├── screens/
│   ├── game_screen.dart     # Game UI: record, imitate, result
│   ├── onboarding_screen.dart # 3-page tutorial
│   └── ...
├── models/
│   ├── phrase_packs.dart    # Phrase data
│   ├── scoring_service.dart # Score calculation
│   └── ...
├── services/
│   ├── audio_manager.dart   # Recording, playback, reversal
│   ├── monetization.dart    # AdMob, IAP
│   ├── voice_effects.dart   # Robot, chipmunk, etc.
│   └── ...
└── l10n/
    └── strings.dart         # Bilingual strings (EN + AR)

android/
├── app/
│   ├── src/main/AndroidManifest.xml
│   ├── build.gradle.kts
│   ├── proguard-rules.pro  # R8 keep rules for Room DB
│   └── key.properties       # (gitignored, not included)
└── ...

ios/
├── Runner.xcodeproj/
├── Runner/
│   ├── PrivacyInfo.xcprivacy
│   └── ...
└── ...
```

## Testing

```bash
flutter test
```

22 tests covering:
- Game flow (record → imitate → score)
- Phrase packs and IAP logic
- Voice effects
- Ad counter persistence

## Deployment

### iOS (App Store)

1. Build: `flutter build ipa --release`
2. Upload via Xcode or Transporter
3. Fill in app metadata (screenshots, description, etc.)
4. Submit for review (~24-48 hours)

### Android (Google Play)

1. Build: `flutter build appbundle --release`
2. Upload AAB to Google Play Console
3. Complete app listing (screenshots, description)
4. Set up closed testing (12 testers, 14 days minimum for new personal accounts)
5. Apply for production access
6. Submit for review (~24 hours)

## Privacy

- **Audio:** Recorded phrases stay on-device only. Never uploaded.
- **Ads:** Device ID, location (coarse), advertising data for AdMob.
- **IAP:** Purchase history tracked by StoreKit 2 / Google Play Billing.
- See [Privacy Policy](https://reversetalk-privacy.web.app) for details.

## Versioning

- **iOS:** 1.0.0 (build 4)
- **Android:** 1.0.0 (build 5)

## License

[Add your license here — e.g., MIT, GPL, Proprietary]

## Contact

For questions or support, contact: [your email]

## Credits

- Audio reversal & effects: Custom implementation
- UI: Flutter Material Design
- Sounds: [Sound library credits]
