# Contributing to Corbase Sync

Thanks for your interest in contributing to **Corbase Sync**! Bug reports, documentation fixes, localization improvements, and pull requests are welcome.

This project is licensed under the [Apache License 2.0](LICENSE) — no CLA is required.

## Stack & Local Setup

Corbase Sync is a minimal, local-first native iOS companion app built with:

- **Core package:** Swift 6 (`Packages/CorbaseSyncCore`, zero third-party dependencies, links `zlib`)
- **App:** SwiftUI, HealthKit (read-only), AppIntents (`CorbaseSync/`)
- **Project generation:** [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`project.yml`)

To generate the Xcode project and configure optional local device signing:

```bash
xcodegen generate
open CorbaseSync.xcodeproj
```

For physical device builds, create an untracked `Config/LocalSigning.xcconfig` (gitignored):

```text
DEVELOPMENT_TEAM = YOUR_TEAM_ID
CODE_SIGN_STYLE = Automatic
```

## Checks Before Opening a Pull Request

Run the same checks enforced by CI:

```bash
swift test --package-path Packages/CorbaseSyncCore
plutil -lint \
  CorbaseSync/Resources/Info.plist \
  CorbaseSync/Resources/PrivacyInfo.xcprivacy \
  CorbaseSync/Resources/en.lproj/*.strings \
  CorbaseSync/Resources/ru.lproj/*.strings
```

For UI or app-target changes, also run `CorbaseSyncTests` in Xcode (or `xcodebuild test`) with zero warnings and zero errors under Swift 6 strict concurrency.

## Project Principles

- **Zero network / zero SDKs:** do not add outbound network requests, analytics, crash reporters, or third-party dependencies.
- **Read-only HealthKit:** authorization requests must keep `toShare: []`.
- **AppIntents trademark safety (`ITMS-90626`):** do not use the word `Apple` in `CorbaseSync/Intents/` titles, descriptions, or shortcut phrases.
- **Localization parity:** keep `en.lproj` and `ru.lproj` strings files (and `L10n.swift` EN/RU entries) in sync.

## Privacy & Git Hygiene

- Never commit personal Apple Health exports (`corbase-*.zip`, `export.zip`), GPX tracks, `Config/LocalSigning.xcconfig`, signing certificates, or provisioning profiles.
- Keep pull requests focused and follow the existing branch conventions (`feature/<name>` for features, `release/<x.y.z>` for release batches).
