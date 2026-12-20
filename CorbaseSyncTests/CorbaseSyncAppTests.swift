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
}
