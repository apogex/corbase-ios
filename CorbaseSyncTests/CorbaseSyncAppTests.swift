import CorbaseSyncCore
import HealthKit
import XCTest
@testable import CorbaseSync

final class CorbaseSyncAppTests: XCTestCase {
    @MainActor
    func testLanguagePreferenceResolution() {
        XCTAssertFalse(L10n.resolve(preference: .en).isRussian)
        XCTAssertTrue(L10n.resolve(preference: .ru).isRussian)
        XCTAssertEqual(L10n.resolve(preference: .en).privacyURL.absoluteString, "https://corbase.app/privacy/")
        XCTAssertEqual(L10n.resolve(preference: .ru).privacyURL.absoluteString, "https://corbase.app/ru/privacy/")
    }

    @MainActor
    func testStoreBlocksFutureAndReversedCustomDates() {
        let suite = UserDefaults(suiteName: "CorbaseSyncAppTests.\(UUID().uuidString)")!
        let store = AppStore(defaults: suite)
        let now = Date()
        store.period = .custom
        store.customStartDate = now
        store.customEndDate = Calendar.current.date(byAdding: .day, value: -2, to: now)!
        XCTAssertFalse(store.isCustomDateValid)
        XCTAssertFalse(store.canExport)

        store.customStartDate = now
        store.customEndDate = Calendar.current.date(byAdding: .day, value: 1, to: now)!
        XCTAssertFalse(store.isCustomDateValid)
        XCTAssertFalse(store.canExport)

        store.customStartDate = Calendar.current.date(byAdding: .day, value: -3, to: now)!
        store.customEndDate = now
        XCTAssertTrue(store.isCustomDateValid)
        XCTAssertTrue(store.canExport)
    }

    @MainActor
    func testLanguageOrderIsENBeforeRU() {
        XCTAssertEqual(LanguagePreference.allCases, [.system, .en, .ru])
    }

    @MainActor
    func testAccentThemeAndSyncIconPersistence() {
        let suiteName = "CorbaseSyncAppTests.accent.\(UUID().uuidString)"
        let suite = UserDefaults(suiteName: suiteName)!
        defer { suite.removePersistentDomain(forName: suiteName) }

        var appliedIcons: [String?] = []
        let store = AppStore(defaults: suite, iconApplier: { appliedIcons.append($0) })
        XCTAssertEqual(store.accentTheme, .orange)
        XCTAssertTrue(store.syncAppIconWithAccent)
        XCTAssertEqual(store.activeBrandIconAssetName, "BrandIcon")

        store.setAccentTheme(.cobalt)
        XCTAssertEqual(store.accentTheme, .cobalt)
        XCTAssertEqual(store.activeBrandIconAssetName, "BrandIconCobalt")
        XCTAssertEqual(appliedIcons, ["AppIconCobalt"])

        store.setSyncAppIconWithAccent(false)
        XCTAssertEqual(store.activeBrandIconAssetName, "BrandIcon")
        XCTAssertEqual(appliedIcons, ["AppIconCobalt", nil])

        let reloaded = AppStore(defaults: suite, iconApplier: { _ in })
        XCTAssertEqual(reloaded.accentTheme, .cobalt)
        XCTAssertFalse(reloaded.syncAppIconWithAccent)
        XCTAssertEqual(reloaded.activeBrandIconAssetName, "BrandIcon")
    }

    @MainActor
    func testHistoryMetaUsesProperWorkoutPluralWithoutShortW() {
        let en = L10n.resolve(preference: .en)
        let singular = en.historyMeta(samples: 1200, workouts: 1, destination: "iCloud Drive")
        XCTAssertTrue(singular.contains("1 workout"))
        XCTAssertFalse(singular.contains("1 w "))
        XCTAssertTrue(singular.contains("samples"))

        let plural = en.historyMeta(samples: 1200, workouts: 3, destination: "iCloud Drive")
        XCTAssertTrue(plural.contains("3 workouts"))
        XCTAssertFalse(plural.contains("3 w "))

        let ru = L10n.resolve(preference: .ru)
        let ruMeta = ru.historyMeta(samples: 1200, workouts: 2, destination: "iCloud Drive")
        XCTAssertTrue(ruMeta.contains("зап."))
        XCTAssertTrue(ruMeta.contains("трен."))

        let enSummaryOne = en.archiveSummary(samples: 1420, workouts: 1, size: "418 KB")
        XCTAssertTrue(enSummaryOne.contains("1,420 samples"))
        XCTAssertTrue(enSummaryOne.contains("1 workout"))
        XCTAssertTrue(enSummaryOne.contains("418 KB"))

        let enSummaryMany = en.archiveSummary(samples: 1420, workouts: 2, size: "418 KB")
        XCTAssertTrue(enSummaryMany.contains("2 workouts"))

        let savedLine = en.savedStatusSubtitle(destination: "iCloud Drive")
        XCTAssertEqual(savedLine, "Saved to iCloud Drive")
        XCTAssertFalse(savedLine.contains("KB"))
        XCTAssertEqual(en.savedStatusSubtitle(destination: "Share Sheet"), "Sent via Share Menu")
        XCTAssertEqual(ru.savedStatusSubtitle(destination: "Share Sheet"), "Отправлено через «Поделиться»")
        XCTAssertFalse(en.autoEnabledSubFolder.lowercased().contains("on open"))
        XCTAssertFalse(ru.autoEnabledSubFolder.lowercased().contains("при открытии"))
    }

    @MainActor
    func testShortcutsStringsContainNoAppleTrademark() {
        let en = L10n.resolve(preference: .en)
        let ru = L10n.resolve(preference: .ru)
        let candidates = [
            en.shortcutsTitle,
            en.shortcutsRowSub,
            en.shortcutsSheetTitle,
            en.shortcutsSheetDesc,
            ru.shortcutsTitle,
            ru.shortcutsRowSub,
            ru.shortcutsSheetTitle,
            ru.shortcutsSheetDesc,
        ] + en.shortcutsStepList + ru.shortcutsStepList

        for text in candidates {
            XCTAssertFalse(
                text.lowercased().contains("apple"),
                "Found forbidden trademark 'apple' in Shortcuts UI string: \(text)"
            )
        }
    }

    @MainActor
    func testBug11OneShotBackfillCursorRollback() {
        let suiteName = "CorbaseSyncAppTests.backfill.\(UUID().uuidString)"
        let suite = UserDefaults(suiteName: suiteName)!
        defer { suite.removePersistentDomain(forName: suiteName) }

        let now = Date(timeIntervalSince1970: 1_798_500_000)
        let recentExport = now.addingTimeInterval(-3600)
        suite.set(recentExport, forKey: "lastSuccessfulExportAt")

        AppStore.applyPaginationFixBackfillIfNeeded(defaults: suite, now: now)
        let afterFirst = suite.object(forKey: "lastSuccessfulExportAt") as? Date
        let expectedFloor = Calendar.current.date(byAdding: .day, value: -14, to: now)!
        XCTAssertEqual(afterFirst, expectedFloor)
        XCTAssertTrue(suite.bool(forKey: "didResetCursorForPaginationFix110"))

        // Second run must NOT roll back a newer export again
        let postFixExport = now.addingTimeInterval(600)
        suite.set(postFixExport, forKey: "lastSuccessfulExportAt")
        AppStore.applyPaginationFixBackfillIfNeeded(defaults: suite, now: now.addingTimeInterval(1200))
        XCTAssertEqual(suite.object(forKey: "lastSuccessfulExportAt") as? Date, postFixExport)

        // Existing cursor older than 14 days must stay untouched
        let oldSuiteName = "CorbaseSyncAppTests.backfillOld.\(UUID().uuidString)"
        let oldSuite = UserDefaults(suiteName: oldSuiteName)!
        defer { oldSuite.removePersistentDomain(forName: oldSuiteName) }
        let olderExport = now.addingTimeInterval(-30 * 86_400)
        oldSuite.set(olderExport, forKey: "lastSuccessfulExportAt")
        AppStore.applyPaginationFixBackfillIfNeeded(defaults: oldSuite, now: now)
        XCTAssertEqual(oldSuite.object(forKey: "lastSuccessfulExportAt") as? Date, olderExport)

        // New install (no prior export) stays nil and sets flag
        let freshSuiteName = "CorbaseSyncAppTests.backfillFresh.\(UUID().uuidString)"
        let freshSuite = UserDefaults(suiteName: freshSuiteName)!
        defer { freshSuite.removePersistentDomain(forName: freshSuiteName) }
        AppStore.applyPaginationFixBackfillIfNeeded(defaults: freshSuite, now: now)
        XCTAssertNil(freshSuite.object(forKey: "lastSuccessfulExportAt"))
        XCTAssertTrue(freshSuite.bool(forKey: "didResetCursorForPaginationFix110"))
    }

    func testSyncFolderDisplayNameAvoidsRawDocumentsForAppContainer() {
        let rootURL = URL(fileURLWithPath: "/private/var/mobile/Library/Mobile Documents/iCloud~com~apogex~corbase~companion/Documents")
        XCTAssertEqual(SyncFolderManager.makeDisplayName(for: rootURL), "Corbase Sync")

        let subURL = URL(fileURLWithPath: "/private/var/mobile/Library/Mobile Documents/iCloud~com~apogex~corbase~companion/Documents/Exports")
        XCTAssertEqual(SyncFolderManager.makeDisplayName(for: subURL), "Corbase Sync / Exports")

        let cloudDocsURL = URL(fileURLWithPath: "/private/var/mobile/Library/Mobile Documents/com~apple~CloudDocs/Corbase/Sync Data")
        XCTAssertEqual(SyncFolderManager.makeDisplayName(for: cloudDocsURL), "iCloud Drive · Corbase / Sync Data")

        let ru = L10n.resolve(preference: .ru)
        for text in [ru.toastSaved, ru.autoEnabledSubFolder, ru.toastFolderAccessLost] {
            XCTAssertFalse(text.lowercased().contains("синка"), "Found awkward slang 'синка' in: \(text)")
        }
    }

    @MainActor
    func testSavePendingToSyncFolderFailureResetsPhaseToFailed() async throws {
        let standard = UserDefaults.standard
        let keys = ["syncDestinationKind", "syncFolderBookmarkData", "syncFolderDisplayName"]
        let savedValues = keys.map { standard.object(forKey: $0) }
        defer {
            for (key, value) in zip(keys, savedValues) {
                if let value {
                    standard.set(value, forKey: key)
                } else {
                    standard.removeObject(forKey: key)
                }
            }
        }
        SyncFolderManager.setManual(defaults: standard)

        let suiteName = "CorbaseSyncAppTests.saveFail.\(UUID().uuidString)"
        let suite = UserDefaults(suiteName: suiteName)!
        defer { suite.removePersistentDomain(forName: suiteName) }

        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("corbase-out-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let archiveURL = tempDir.appendingPathComponent("test-export.zip")
        try Data("zip".utf8).write(to: archiveURL)

        let now = Date()
        let manifest = ExportManifest(
            appVersion: "1.1.0",
            exportedAt: "2026-12-28T10:00:00Z",
            rangeStart: "2026-12-27T10:00:00Z",
            rangeEnd: "2026-12-28T10:00:00Z",
            deviceTZ: "UTC",
            counts: ExportCounts(samples: 10, sleep: 1, workouts: 0, activitySummaries: 1, routes: 0)
        )
        let result = ExportRunResult(
            archive: BuiltArchive(fileURL: archiveURL, filename: "test-export.zip", sizeBytes: 3, manifest: manifest),
            rangeStart: now.addingTimeInterval(-3600),
            rangeEnd: now
        )

        let store = AppStore(defaults: suite, iconApplier: { _ in })
        store.pendingResult = result
        store.phase = .running(stepIndex: 3, progress: 0.95)
        XCTAssertFalse(store.canExport)

        await store.savePendingToSyncFolder()

        if case .failed = store.phase {
            // Expected: failure transitions out of .running
        } else {
            XCTFail("Expected phase to be .failed, got \(store.phase)")
        }
        XCTAssertTrue(store.canExport)
    }

    @MainActor
    func testCompleteShareDismissedCleansUpPendingDirAndResetsPhase() throws {
        let suiteName = "CorbaseSyncAppTests.shareDismiss.\(UUID().uuidString)"
        let suite = UserDefaults(suiteName: suiteName)!
        defer { suite.removePersistentDomain(forName: suiteName) }

        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("corbase-out-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let archiveURL = tempDir.appendingPathComponent("test-share.zip")
        try Data("zip".utf8).write(to: archiveURL)

        let now = Date()
        let manifest = ExportManifest(
            appVersion: "1.1.0",
            exportedAt: "2026-12-28T10:00:00Z",
            rangeStart: "2026-12-27T10:00:00Z",
            rangeEnd: "2026-12-28T10:00:00Z",
            deviceTZ: "UTC",
            counts: ExportCounts(samples: 5, sleep: 0, workouts: 0, activitySummaries: 0, routes: 0)
        )
        let result = ExportRunResult(
            archive: BuiltArchive(fileURL: archiveURL, filename: "test-share.zip", sizeBytes: 3, manifest: manifest),
            rangeStart: now.addingTimeInterval(-3600),
            rangeEnd: now
        )

        let store = AppStore(defaults: suite, iconApplier: { _ in })
        store.pendingResult = result
        store.showShareSheet = true
        store.phase = .done(samples: 5, workouts: 0, sizeBytes: 3, destination: "Share Menu", fileURL: archiveURL)

        store.completeShare(completed: false, activityName: nil)

        XCTAssertFalse(store.showShareSheet)
        XCTAssertNil(store.pendingResult)
        XCTAssertEqual(store.phase, .idle)
        XCTAssertFalse(FileManager.default.fileExists(atPath: archiveURL.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: tempDir.path))
    }

    func testAppleStandHourCategoryTypeAndTextMapping() {
        let code = "HKCategoryTypeIdentifierAppleStandHour"
        XCTAssertNotNil(HealthKitCatalog.categoryType(for: code))
        XCTAssertEqual(
            HealthKitCatalog.categoryText(code: code, rawValue: HKCategoryValueAppleStandHour.stood.rawValue),
            "HKCategoryValueAppleStandHourStood"
        )
        XCTAssertEqual(
            HealthKitCatalog.categoryText(code: code, rawValue: HKCategoryValueAppleStandHour.idle.rawValue),
            "HKCategoryValueAppleStandHourIdle"
        )
    }

    func testPurgeOrphanedTempExportsRespectsActiveRegistryAndStageMarker() throws {
        let fm = FileManager.default
        let now = Date()
        let staleDate = now.addingTimeInterval(-7200)

        let outDir = fm.temporaryDirectory
            .appendingPathComponent("corbase-out-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: outDir, withIntermediateDirectories: true)
        let archiveURL = outDir.appendingPathComponent("corbase-active-test.zip")
        try Data("zip".utf8).write(to: archiveURL)
        try fm.setAttributes([.modificationDate: staleDate], ofItemAtPath: archiveURL.path)
        try fm.setAttributes([.modificationDate: staleDate], ofItemAtPath: outDir.path)

        SyncFolderManager.registerActiveTempURL(archiveURL)
        defer {
            SyncFolderManager.unregisterActiveTempURL(archiveURL)
            try? fm.removeItem(at: outDir)
        }

        SyncFolderManager.purgeOrphanedTempExports(olderThan: 3600, now: now)
        XCTAssertTrue(fm.fileExists(atPath: outDir.path))
        XCTAssertTrue(fm.fileExists(atPath: archiveURL.path))

        SyncFolderManager.unregisterActiveTempURL(archiveURL)
        SyncFolderManager.purgeOrphanedTempExports(olderThan: 3600, now: now)
        XCTAssertFalse(fm.fileExists(atPath: outDir.path))

        let stageDir = fm.temporaryDirectory
            .appendingPathComponent("corbase-stage-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: stageDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: stageDir) }

        let markerURL = stageDir.appendingPathComponent(SyncFolderManager.activeStageMarkerFilename)
        try Data().write(to: markerURL)
        try fm.setAttributes([.modificationDate: now], ofItemAtPath: markerURL.path)
        try fm.setAttributes([.modificationDate: staleDate], ofItemAtPath: stageDir.path)

        SyncFolderManager.purgeOrphanedTempExports(olderThan: 3600, now: now)
        XCTAssertTrue(fm.fileExists(atPath: stageDir.path))

        try fm.setAttributes([.modificationDate: staleDate], ofItemAtPath: markerURL.path)
        try fm.setAttributes([.modificationDate: staleDate], ofItemAtPath: stageDir.path)

        SyncFolderManager.purgeOrphanedTempExports(olderThan: 3600, now: now)
        XCTAssertFalse(fm.fileExists(atPath: stageDir.path))
    }
}
