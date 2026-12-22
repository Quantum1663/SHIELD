# SHIELD

[![Flutter CI](https://github.com/Quantum1663/SHIELD/actions/workflows/flutter-ci.yml/badge.svg)](https://github.com/Quantum1663/SHIELD/actions/workflows/flutter-ci.yml)

SHIELD is a Flutter-based women safety and emergency response app built to help users act quickly in unsafe situations. It combines fast emergency triggers, discreet alerts, journey monitoring, trusted contacts, private Safety Circles, responder planning, and privacy-focused features such as camouflage mode and app lock.

## Overview

SHIELD is designed around a few core use cases:

- `Full Panic` for immediate danger
- `Alert Family` for discreet help
- `Get Home Safe` for late travel and trip monitoring
- `Safety Circles` for grouped support such as family, hostel, campus, workplace, or neighborhood
- `Responder Overview` for seeing who is expected to call first, back up, and escalate
- `Dry-run testing` so support circles can be rehearsed safely without sending real alerts

## Features

- Central Safety Button with tap, double-tap, and hold flows
- `Full Panic` emergency path
- `Alert Family` discreet help path
- `Get Home Safe` timer with trip details. If you miss your arrival time while the app is closed, a native Android alarm receiver texts your Alert Family circle directly from the app's SQLite data
- Live location texts during Get Home Safe (every 5, 10 or 15 minutes) with your coordinates, a maps link and ETA
- Journey updates such as `Running Late`, `Route Update`, and `Changed Vehicle`
- Trusted contacts with priority and preferred-caller roles
- Safety Circles for private grouped routing
- Responder overview with circle-based response order
- Circle dry-run testing with preview and success confirmation
- Incident history stored locally
- Camouflage mode and stealth wording
- App lock with PIN
- Android quick access surfaces:
  - persistent notification actions
  - home-screen widget
  - Quick Settings tile
  - app-icon shortcuts

## Download

Grab the latest APK from [Releases](https://github.com/Quantum1663/SHIELD/releases). Every CI run also uploads a test APK as a workflow artifact.

## How alerts are routed

Each trusted contact has a response order and can be marked as the person who calls back first. Safety Circles group those contacts and say which alert types they receive:

| Alert | What happens |
| --- | --- |
| Full Panic | Texts your location to the Full Panic circle(s), then calls 112 |
| Alert Family | Texts your location to the Alert Family circle(s), no call |
| Journey updates | Live location and trip updates go to the journey circle(s) |
| Missed arrival | Get Home Safe expiry escalates as Alert Family |

If no circle is switched on for an alert type, every trusted contact receives it, so the app still works before any circles are set up. A person in two circles is texted once. The Circles tab shows this as a **Responder overview**, and each alert type has a **Dry run** button that builds the exact message and records it in History without sending anything.

## Tech Stack

- Flutter
- Dart
- Riverpod
- SQLite (`sqflite`)
- Flutter Secure Storage
- Android native integrations through platform channels (Kotlin `SmsManager`, call intents, `AlarmManager`, app widget, Quick Settings tile, dynamic shortcuts)

## Project Structure

```text
lib/
  core/
  features/
    sos/
      application/
      data/
      domain/
      presentation/
  services/

android/
ios/
web/
windows/
```

## Main Modules

### Safety

The live emergency screen for:

- Full Panic
- Alert Family
- Get Home Safe
- quick audience and responder visibility

### Prepare

The setup and rehearsal area for:

- device shortcuts
- responder overview
- message previews
- privacy and stealth settings

### Circles

The grouped-support area for:

- creating Safety Circles
- choosing circle members
- deciding whether a circle is used for `Full Panic` and/or `Alert Family`
- reviewing circle coverage

### Contacts

The trusted contacts area for:

- adding contacts
- assigning response order
- marking the preferred caller

### History

The local incident log for:

- emergency actions
- journey events
- dry-run circle tests

## Supported Targets

SHIELD is primarily designed for Android.

Current support expectations:

- `Android`: best-supported platform
- `iOS`: partial support, but some flows are more limited
- `Web/Desktop`: not production-ready yet

Notes:

- Some emergency features depend on Android-specific capabilities.
- Web and desktop builds currently need additional compatibility work, especially around local storage and platform-specific plugins.

## Running the Project

### Prerequisites

- Flutter SDK
- Android Studio or Android SDK
- A connected Android device or emulator

### Install dependencies

```bash
flutter pub get
```

### Run on Android

```bash
flutter run
```

### Analyze

```bash
flutter analyze
```

### Test

```bash
flutter test
```

Tests live in `shield_app/test/`:

- `domain/` covers the data models, alert routing (which circle gets which alert), the tap-pattern trigger and the SOS state machine.
- `data/` runs the real SQLite repository on an in-memory database, including the v1 to v2 schema migration.
- `application/` covers `SafetyDashboardController` against an in-memory repository and a fake SMS/call gateway: contacts, circles, Full Panic and Alert Family routing, dry runs, Get Home Safe and live location timing.
- `widget_test.dart` renders the home screen and the Circles tab with platform channels mocked.

## Continuous Integration

Every push to `main` and every pull request runs [Flutter CI](.github/workflows/flutter-ci.yml) on Flutter 3.38.10:

1. `flutter analyze` (fails on errors and warnings)
2. `flutter test --coverage`
3. `flutter build apk --release`, uploaded as the `shield-app-release-apk` artifact on the workflow run

Pushing a tag such as `v1.1.0` runs [Release APK](.github/workflows/release.yml), which builds the APK and attaches it to a GitHub Release. It signs with your own key if the `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD` secrets are set, and with the debug key otherwise (fine for sideloading, not for the Play Store).

## Important Notes

- SHIELD is a project/prototype and should not be treated as a certified emergency service.
- Test emergency features carefully.
- Use dry-run flows when rehearsing Safety Circles.
- Avoid triggering real emergency calls or alerts during casual testing.

## Current Limitations

- Windows desktop build may require additional local toolchain support for some plugins.
- Web launch currently needs further database/storage adaptation.
- Safety Circles are local/private today and are not yet a live public community network.
- Live location texts run while the app process is alive. If Android stops the app mid-trip, the native alarm still texts your circle on a missed arrival, but periodic location texts pause until the app is reopened.
- Alerts go out as SMS, so they need SMS permission and a SIM with balance; there is no internet fallback yet.
- True offline nearby community alerting is still a future enhancement.

## Future Scope

- live community responder network
- offline nearby beacon support
- background-safe escalation improvements
- wearable integration
- cloud backup and sync
- multilingual support
- stronger web and desktop compatibility

## Screenshots

Rendered from the app itself (`flutter test screenshot_test --update-goldens`) with demo data.

| Safety | Get Home Safe | Safety Circles |
| :---: | :---: | :---: |
| <img src="docs/screenshots/safety.png" alt="Safety screen" width="240"> | <img src="docs/screenshots/journey.png" alt="Active journey with live location" width="240"> | <img src="docs/screenshots/circles.png" alt="Safety Circles" width="240"> |
| **Responder overview** | **Dry run** | **Contacts** |
| <img src="docs/screenshots/responder-overview.png" alt="Responder overview" width="240"> | <img src="docs/screenshots/dry-run.png" alt="Circle dry-run preview" width="240"> | <img src="docs/screenshots/contacts.png" alt="Trusted contacts" width="240"> |
| **History** | **Prepare** | **Camouflage mode** |
| <img src="docs/screenshots/history.png" alt="Incident history" width="240"> | <img src="docs/screenshots/prepare.png" alt="Prepare screen" width="240"> | <img src="docs/screenshots/camouflage.png" alt="Camouflage mode" width="240"> |

## Author

Built by SAMI ([@Quantum1663](https://github.com/Quantum1663)).
