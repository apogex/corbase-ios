# Corbase Sync (iOS Companion)

[Download on the App Store](https://apps.apple.com/app/id6850810423) · [Changelog](CHANGELOG.md) · [corbase.app](https://corbase.app) · [Corbase](https://github.com/apogex/corbase) · [Privacy](https://corbase.app/privacy/)

Minimal native iOS companion app that exports Apple Health data to a clean local `.zip` archive (`corbase-YYYYMMDD-HHMMSS.zip`, `schema_version: 1`) for desktop **Corbase** or any personal health analysis workflow.

- **Bundle ID:** `com.apogex.corbase.companion`
- **Minimum OS:** iOS 17.0+ (built with Xcode 27.1+ / iOS 27.1 SDK+ for iPhone Duo adaptation)
- **Stack:** Swift 6, SwiftUI, HealthKit, AppIntents (Apple Shortcuts), pure Swift + `zlib` ZIP writer
- **Privacy:** 0 network requests, no analytics, no third-party SDKs, no subscriptions or IAP

## Features

- **54 Apple Health Metrics (Read-Only):** 6 categories (Heart, Sleep, Vitals, Activity including Stand Time & Hours / `AppleStandHour`, Running & Biomechanics, Body), plus Activity Rings and optional GPX 1.1 workout routes.
- **Flexible Date Ranges:** `Since last` (with `-30m` overlap and `-24h` sleep lookback to catch delayed Apple Watch revisions), `7 days`, `1 month`, `3 months`, `All time`, or a custom date range, with manual metric category selection.
- **Three Export Destinations:** app `iCloud Drive` container, any Custom Folder via `Files`, or the system `Share Menu`.
- **Automation & Themes:** optional Auto-Export on open (quiet 15-minute cooldown), Apple Shortcuts automation (`Export Health Data to Corbase`), 5 accent themes (`Orange`, `Coral`, `Cobalt`, `Emerald`, `Graphite`) with synchronized alternate app icons, Light/Dark modes, and English & Russian localization.

## Project Setup

Generate the Xcode project with [XcodeGen](https://github.com/yonaskolb/XcodeGen):

```bash
xcodegen generate
open CorbaseSync.xcodeproj
```

For local signing on a physical device, create an untracked `Config/LocalSigning.xcconfig` (gitignored) with your Team ID:

```text
DEVELOPMENT_TEAM = YOUR_TEAM_ID
CODE_SIGN_STYLE = Automatic
```

## Core Package Tests

Run unit tests for the pure Swift export core (`CorbaseSyncCore`):

```bash
swift test --package-path Packages/CorbaseSyncCore
```

## Archive Format (`schema_version: 1`)

```text
corbase-YYYYMMDD-HHMMSS.zip
├── manifest.json            # format: "corbase-ios", schema_version: 1
├── samples.csv              # HKQuantity / HKCategory (except sleep)
├── sleep.csv                # Sleep stages (Deep, Core, REM, Awake, InBed, Sleep)
├── workouts.json            # Workouts with weather, events, effort_score, stats, route_file
├── activity_summaries.csv   # Move / Exercise / Stand rings
└── routes/                  # Optional GPX 1.1 workout tracks
    └── workout_<uuid>.gpx
```

## Privacy & Licensing

- **License:** [Apache License 2.0](LICENSE) (SPDX: `Apache-2.0`).
- **Privacy Policy:** [corbase.app/privacy](https://corbase.app/privacy/) (EN) · [corbase.app/ru/privacy](https://corbase.app/ru/privacy/) (RU).
- **Security Policy:** see [SECURITY.md](SECURITY.md) for private vulnerability reporting.
- **Contributing:** see [CONTRIBUTING.md](CONTRIBUTING.md) for local development and pull request guidelines.
- **Disclaimer:** For informational and training-export purposes only; not a medical device.
- **Trademarks:** Corbase Sync is an independent open-source project and is not affiliated with Apple Inc. Apple, Apple Health, HealthKit, iPhone, iCloud, iCloud Drive, and App Store are trademarks of Apple Inc.

This repository contains no personal health data, signing certificates, or provisioning profiles. All exports stay strictly on-device until saved to a user-selected folder in Files or shared via the system Share Menu. Exported `corbase-*.zip` archives are standard unencrypted ZIP files (matching Apple Health's own `export.zip`); when stored in iCloud Drive they are protected by iCloud's standard encryption and automatically moved to Trash by Corbase after import.
