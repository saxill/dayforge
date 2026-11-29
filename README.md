<div align="center">

# Dayforge

**A small personal operating system for daily rituals.**
Habits, focus time, spending, brain training, a reading shelf, and private motivation pairing, on iOS and Android.

![iOS](https://img.shields.io/badge/iOS-17%2B-1f2937?logo=apple&logoColor=white)
![Android](https://img.shields.io/badge/Android-API%2035%2B-3ddc84?logo=android&logoColor=white)
![SwiftUI](https://img.shields.io/badge/SwiftUI-native-F05138?logo=swift&logoColor=white)
![Compose](https://img.shields.io/badge/Jetpack%20Compose-native-4285F4?logo=jetpackcompose&logoColor=white)
![Worker](https://img.shields.io/badge/Cloudflare-Workers-F38020?logo=cloudflare&logoColor=white)
![License](https://img.shields.io/badge/license-MIT-blue)

<br>

<img src="dist/ios-today.png" width="220" alt="Today dashboard" />
<img src="dist/ios-focus.png" width="220" alt="Focus timer" />
<img src="dist/ios-discover-ai.png" width="220" alt="Discover AI Brief" />

</div>

## Screenshots

<table>
  <tr>
    <td align="center"><img src="dist/ios-today.png" width="180" alt="Today" /><br><b>Today</b><br><sub>Pulse, habits, alarm, spending</sub></td>
    <td align="center"><img src="dist/ios-focus.png" width="180" alt="Focus" /><br><b>Focus</b><br><sub>Configurable timer and stats</sub></td>
    <td align="center"><img src="dist/ios-discover-ai.png" width="180" alt="Discover" /><br><b>Discover</b><br><sub>AI Brief and Manga Shelf</sub></td>
    <td align="center"><img src="dist/ios-article.png" width="180" alt="Reader" /><br><b>Reader</b><br><sub>Article reading view</sub></td>
    <td align="center"><img src="dist/ios-profile.png" width="180" alt="Profile" /><br><b>Profile</b><br><sub>Account, theme, sync, pairing</sub></td>
  </tr>
</table>

<sub>Captured on an iPhone 17 Pro simulator running iOS 26.3. There are no Android runtime screenshots yet; the Android app compiles and can be run on an API 35+ emulator or device.</sub>

## Features

- **Today**: a daily Pulse score, habit checklist with streaks, wake-up alarm, spending log, brain-training drills, and a daily brief.
- **Focus**: configurable timer with stats; Live Activity on iOS, ongoing timer state on Android.
- **Discover**: AI Brief feed and a Manga Shelf with reader and source links.
- **Profile**: theme, customizable Today cards, email auth, cloud sync.
- **Team pairing**: share an aggregate motivation score with a partner. Habit names, expenses, alarms, and notes never leave your device.
- **Widgets**: WidgetKit on iOS, App Widget on Android.

| Area | iOS | Android |
| --- | --- | --- |
| Today dashboard | Pulse, habits, alarm, spending, brief, brain training | Pulse, habits, alarm, spending, brief, brain training |
| Focus | Configurable timer, stats, Live Activity | Configurable timer, stats, ongoing timer state |
| Discover | AI Brief, Manga Shelf, reader/source links | AI Brief, Manga Shelf, progress/source links |
| Profile | Theme, Today cards, auth, sync, team pairing | Theme, Today cards, auth, sync, team pairing |
| Widgets | WidgetKit | Android App Widget |

The Android client is a platform-native implementation rather than a source translation. It substitutes an ongoing timer state for iOS Live Activities and uses the Android Sharesheet and notifications instead of Apple-specific integrations.

## Repository layout

```
Dayforge/           SwiftUI iOS app
Shared/             Code shared by the app and widgets
DayforgeWidgets/    WidgetKit extension
android/            Jetpack Compose Android app
worker/             Cloudflare Worker: sync and pairing API
dist/               Prebuilt debug builds and screenshots
```

## Download

Prebuilt debug builds are in [`dist/`](dist/):

- [`Dayforge-ios-debug.ipa`](dist/Dayforge-ios-debug.ipa)
- [`Dayforge-android-debug.apk`](dist/Dayforge-android-debug.apk)
- [`Dayforge-android-release-unsigned.apk`](dist/Dayforge-android-release-unsigned.apk): sign with your own keystore before distributing.

## Getting started

### iOS

Requirements: Xcode 17 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
xcodegen generate
xcodebuild -project Dayforge.xcodeproj \
  -scheme Dayforge \
  -destination 'generic/platform=iOS' \
  -configuration Debug \
  build
```

Sign with your own Apple Developer Team. The checked-in bundle and app-group identifiers are development identifiers and will likely need changing for your account.

### Android

Requirements: Android SDK API 35+, Build Tools 35+, JDK 17, Gradle 8.11+.

```bash
cd android
JAVA_HOME=/path/to/jdk-17 gradle assembleDebug
```

The APK is written to `android/app/build/outputs/apk/debug/app-debug.apk`. The app runs offline with local sample data; sign-in, sync, and pairing use the same Worker API as iOS.

### Worker

```bash
node worker/test.mjs
```

To deploy your own: copy `worker/wrangler.toml.example` to `worker/wrangler.toml`, create a KV namespace, set the binding ID, then run `npx wrangler deploy`.

## Privacy

The pairing API shares only aggregate motivation metrics and daily history. Habit names/IDs, expenses, alarms, manga files, and notes are not part of the partner payload. Before production use, deploy the Worker and KV namespace under your own Cloudflare account and review authentication rate limits, CORS, retention, and account-deletion cleanup. See [SECURITY.md](SECURITY.md).

The original raw MangaPin backup is intentionally not published because it contains personal reading history and embedded third-party cover data. Import your own backup in the app, or add a rights-cleared fixture locally.

## License

MIT. See [LICENSE](LICENSE).
