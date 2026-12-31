# Changelog

All notable changes to **Corbase Sync** (iOS) are documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.1.1] - 2026-12-31

### Added

- **Apple Stand Hour Support:** bundled `HKCategoryTypeIdentifierAppleStandHour` under `Stand Time & Hours` (matching Apple Health `export.xml` values `HKCategoryValueAppleStandHourStood` / `HKCategoryValueAppleStandHourIdle`), with an automatic one-time HealthKit read-permission refresh on the next manual export.

### Fixed

- **Workout Humidity Scaling (`weather_humidity_pct`):** normalized `HKMetadataKeyWeatherHumidity` output to `0...100%` (fixing a 100x scaling bug where Apple Health returned values like `7400%` instead of `74%`).
- **Workout Effort Score (`effort_score`):** populated `effort_score` in `workouts.json` on iOS 18+ by matching Phase 0 `WorkoutEffortScore` / `EstimatedWorkoutEffortScore` samples to workout intervals (preferring manual RPE scores over estimated ones, with fallback to `allStatistics`).
- **Direct HealthKit Source/Device Metadata Reads:** removed raw `ObjectIdentifier` caching from `SampleMetadataCache` (`sourceNameCache` and `deviceCache`), always reading `source.name` and `device.name ?? device.model` directly from `HKSource` and `HKDevice` to eliminate any possibility of pointer-reuse misattribution during exports.
- **Reliability, Contrast & Accessibility Polish:** guarded export authorization against double-tap re-entrancy, sanitized non-finite humidity and effort scores, protected active export archives from background purge, and tightened WCAG AA badge/button contrast, VoiceOver grouping, and 375pt RU layout scaling.

## [1.1.0] - 2026-12-30

### Added

- **Accent Themes & Alternate App Icons:** added 5 accent color presets (`Orange`, `Coral`, `Cobalt`, `Emerald`, `Graphite`) with synchronized alternate home-screen icons and brand header icons.
- **Native iOS "Quiet Precision" Redesign:** refreshed Home, Onboarding, Metrics Picker, Settings, Export History, and Destination Picker sheets with unified cards, concentric radii, and neutral segmented controls.
- **Shortcuts Automation Guide:** added an in-app Shortcuts setup sheet (`ShortcutsLink`) for scheduled daily exports.
- **Readable Export Window Duration:** replaced the technical `-30m` badge on `Since last` with human-readable window durations (`< 1m`, `45m`, `3h 30m`, `3 d` in EN and RU).

### Changed

- **Expanded Sleep Lookback Window:** widened the `Since last` incremental lookback for sleep stages (`sleep.csv`) from `-30m` to `-24h` (capped at 90 days) so delayed Apple Watch sleep revisions are captured reliably.
- **Human-Friendly Copy & Quiet Auto-Export Cooldown:** refined standalone EN/RU wording across all screens, moved the Auto-Export description inline inside Settings, and silently skipped auto-export during the 15-minute cooldown while keeping the `Synced` status card visible.
- **WCAG AA Contrast & Accessibility:** updated Light/Dark button foregrounds, dynamic `accentText` tokens, semantic status colors, muted text contrast, VoiceOver labels/selection traits, onboarding step announcements, Dynamic Type scaling, and Reduce Motion handling.
- **Archive I/O Hardening & Performance:** isolated output ZIPs in unique `corbase-out-<UUID>/` temporary directories with partial-ZIP cleanup on error, applied `FileProtectionType.completeUntilFirstUserAuthentication` on temp archives and Shortcuts `.returnFile` outputs, switched overwrites to atomic `replaceItemAt` inside `NSFileCoordinator`, added `autoreleasepool` + zero-copy streaming ZIP writes, batched GPX output, and optimized `ISO8601OffsetFormatter` buffer encoding.

### Fixed

- **HealthKit Pagination Truncation:** handled `deletedObjects` pages in `HKAnchoredObjectQuery` (with a 10,000-page safety ceiling) and added a one-shot 14-day cursor backfill on upgrade so recent records are never skipped.
- **Source/Device Metadata Attribution:** reset `SampleMetadataCache` per paginated HealthKit page to prevent `ObjectIdentifier` pointer reuse from misattributing `source_name` / `device` during multi-year exports.
- **Export Recovery & Container Display Name:** reset `phase` to `.failed` on folder write errors so the Export button never stays stuck spinning, cleaned up temp archives when dismissing Share Menu, and resolved the app iCloud container name instead of raw `"Documents"`.

## [1.0.0] - 2026-12-27

### Added

- **Initial Open-Source Release:** minimal native iOS companion app (`iOS 17.0+`, iPhone, Swift 6, SwiftUI) with 0 network requests, no analytics, no third-party SDKs, and no subscriptions or IAP.
- **Read-Only Apple Health Export:** exports local `corbase-YYYYMMDD-HHMMSS.zip` archives (`schema_version: 1`) containing `manifest.json`, `samples.csv`, `sleep.csv`, `workouts.json`, `activity_summaries.csv`, and optional GPX 1.1 workout routes (`routes/workout_<uuid>.gpx`).
- **Flexible Destinations:** supports the app's `iCloud Drive` container (with `setUbiquitous` + `NSMetadataQuery` sync nudge), custom user-selected folders (`NSFileCoordinator` + security-scoped bookmark), and the system Share Menu.
- **Export Controls & Automation:** includes presets (`Since last` with `-30m` overlap, `7 days`, `1 month`, `3 months`, `All time` default before first export, custom date range), manual metric category selection, Auto-Export on open, Export History, and Shortcuts AppIntent (`Export Health Data`).
- **Localization, Privacy & Compliance:** full English and Russian localization, `PrivacyInfo.xcprivacy`, [SECURITY.md](SECURITY.md), and [Apache-2.0](LICENSE) license.

[1.1.1]: https://github.com/apogex/corbase-ios/compare/v1.1.0...v1.1.1
[1.1.0]: https://github.com/apogex/corbase-ios/compare/v1.0.0...v1.1.0
[1.0.0]: https://github.com/apogex/corbase-ios/releases/tag/v1.0.0
