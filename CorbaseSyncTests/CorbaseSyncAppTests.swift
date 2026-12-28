import CorbaseSyncCore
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
            en.shortcutTipTitle,
            en.shortcutTipBody,
            en.shortcutsTitle,
            en.shortcutsRowSub,
            en.shortcutsSheetTitle,
            en.shortcutsSheetDesc,
            en.shortcutsOpen,
            ru.shortcutTipTitle,
            ru.shortcutTipBody,
            ru.shortcutsTitle,
            ru.shortcutsRowSub,
            ru.shortcutsSheetTitle,
            ru.shortcutsSheetDesc,
            ru.shortcutsOpen,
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
        for text in [ru.toastSaved, ru.autoEnabledSubFolder, ru.sheetSave, ru.toastFolderAccessLost] {
            XCTAssertFalse(text.lowercased().contains("синка"), "Found awkward slang 'синка' in: \(text)")
        }
    }
}
