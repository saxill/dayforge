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

- **Today**: a daily Pulse score, a habit checklist with streaks and countable habits (like 8 glasses of water), a habit history with completion rates, a habit streak heatmap, wake-up alarm, spending log, brain-training drills, and a daily brief.
- **Focus**: configurable timer with stats; Live Activity on iOS, ongoing timer state on Android.
- **Discover**: AI Brief feed (live stories with AI summaries and full article text on iOS) and a Manga Shelf with reader and source links.
- **Profile**: 14 themes and a profile photo on iOS, customizable and reorderable Today cards, email auth, cloud sync, and account deletion that asks for your password.
- **Team pairing**: share an aggregate motivation score with a partner. Habit names, expenses, alarms, and notes never leave your device.
- **Widgets**: 14 WidgetKit widgets on iOS, including lock-screen versions of several. There is no Android widget yet.

| Area | iOS | Android |
| --- | --- | --- |
| Today dashboard | Pulse, habits (counters, history, streak heatmap), alarm, spending, brief, brain training | Pulse, habits with streaks, alarm, spending, brief, brain training |
| Focus | Configurable timer, stats, Live Activity | Configurable timer, stats, ongoing timer state |
| Discover | Live AI Brief with full article text, Manga Shelf, reader/source links | AI Brief (built-in sample stories), Manga Shelf, progress/source links |
| Profile | 14 themes, profile photo, reorderable Today cards, auth, sync, team pairing | 3 themes, show/hide Today cards, auth, sync, team pairing |
| Widgets | WidgetKit (14 widgets, lock-screen versions) | None yet |

The Android client is a platform-native implementation rather than a source translation. It substitutes an ongoing timer state for iOS Live Activities and uses the Android Sharesheet and notifications instead of Apple-specific integrations.

## Widgets

Dayforge ships these iOS widgets. All of them follow the app theme (Moss, Midnight, Mono, Snow and the rest). The Spending (and Daily budget), Habits, Water tracking and Word clock widgets also come as Lock Screen widgets.

| Widget | What it does |
| --- | --- |
| Spending | This month against your budget, with quick add |
| Daily budget | What is left to spend today, as a dot-matrix number (the small Spending widget, and on the Lock Screen) |
| Focus | Current focus timer and session status |
| Habits | Tick habits and count water or other countable habits, right from the Home Screen |
| Water tracking | Glasses today as a dotted grid, tap to add |
| Alarm | Next wake-up with a countdown |
| AI Brief | Top story from the live news feed |
| Days remaining | Days left in the year as a dot grid |
| Battery hearts | Battery level as 25 dotted hearts |
| Word clock | The time spelled out in lit letters |
| Dayforge pulse | Your 0 to 100 day score as a ring with a dotted number |
| Brain training | Your Daily drill status, streak and best Sprint and Marathon scores |
| Brain training (score) | Your best drill score as one big dotted number |
| Habit streak | Habits finished per day as a heatmap, from your real history only |
| Manga watch list | The series you imported, with the latest chapter of each |

The dot-matrix widget style and several of the widget ideas were taken from the Nothing Playground community apps at <https://playground.nothing.tech/apps>. The widgets here are our own SwiftUI implementations, not copies of those apps' code.

### Inspiration

Reference screenshots from the Nothing Playground that these widgets were modelled on. They belong to their original authors.

| Day Progress by HarimJimenez | Anime Watch List by KhushalHathia | Word clock |
| --- | --- | --- |
| <img src="docs/inspiration/day-progress.png" width="240" alt="Day Progress widget"> | <img src="docs/inspiration/anime-watch-list.png" width="240" alt="Anime Watch List widget"> | <img src="docs/inspiration/word-clock.png" width="240" alt="Word clock widget"> |
| Became the Dayforge pulse widget | Became the Manga watch list widget | Became the Word clock widget |

Source: <https://playground.nothing.tech/apps>

## Repository layout

```
Dayforge/           SwiftUI iOS app
Shared/             Code shared by the app and widgets
DayforgeWidgets/    WidgetKit extension
android/            Jetpack Compose Android app
worker/             Cloudflare Worker: sync, pairing, live news and AI brief API
dist/               Prebuilt debug builds and screenshots
```

## Download

Prebuilt debug builds are in [`dist/`](dist/). They and the screenshots above were made before habit history, the heatmap, the new widgets and the extra themes, so build from source for the current app.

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
