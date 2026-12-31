import CorbaseSyncCore
import Foundation
import Observation
import SwiftUI
import UIKit

enum SidebarDestination: String, Hashable, Sendable {
    case metrics
    case settings
    case history
}

@MainActor
@Observable
final class AppStore {
    private static let onboardingKey = "hasCompletedOnboarding"
    private static let autoModeKey = "autoExportMode"
    private static let languageKey = "languagePreference"
    private static let displayModeKey = "displayMode"
    private static let accentThemeKey = "accentTheme"
    private static let syncAppIconKey = "syncAppIconWithAccent"
    private static let selectedMetricsKey = "selectedMetricIDs"
    private static let includeGPXKey = "includeGPX"
    private static let gpxManualKey = "gpxManualOverride"
    private nonisolated static let lastExportKey = "lastSuccessfulExportAt"
    private nonisolated static let paginationBackfillKey = "didResetCursorForPaginationFix110"
    private nonisolated static let paginationBackfillDays = 14
    private nonisolated static let historyKey = "exportHistory"
    private static let requestedCodesKey = "requestedHealthKitCodes"
    private nonisolated static let maxHistoryEntries = 20

    // Persisted settings
    var hasCompletedOnboarding: Bool {
        didSet { defaults.set(hasCompletedOnboarding, forKey: Self.onboardingKey) }
    }
    var autoExportMode: AutoExportMode {
        didSet { defaults.set(autoExportMode.rawValue, forKey: Self.autoModeKey) }
    }
    var languagePreference: LanguagePreference {
        didSet { defaults.set(languagePreference.rawValue, forKey: Self.languageKey) }
    }
    var displayMode: DisplayMode {
        didSet { defaults.set(displayMode.rawValue, forKey: Self.displayModeKey) }
    }
    var accentTheme: AccentTheme {
        didSet { defaults.set(accentTheme.rawValue, forKey: Self.accentThemeKey) }
    }
    var syncAppIconWithAccent: Bool {
        didSet { defaults.set(syncAppIconWithAccent, forKey: Self.syncAppIconKey) }
    }
    var selectedMetricIDs: Set<String> {
        didSet { defaults.set(Array(selectedMetricIDs).sorted(), forKey: Self.selectedMetricsKey) }
    }
    var includeGPX: Bool {
        didSet { defaults.set(includeGPX, forKey: Self.includeGPXKey) }
    }
    var gpxManualOverride: Bool {
        didSet { defaults.set(gpxManualOverride, forKey: Self.gpxManualKey) }
    }
    var lastSuccessfulExportAt: Date? {
        didSet { defaults.set(lastSuccessfulExportAt, forKey: Self.lastExportKey) }
    }
    var exportHistory: [ExportHistoryEntry]
    var syncDestinationKind: SyncDestinationKind
    var syncFolderDisplayName: String?

    // Scene-scoped UI state (preserved across iPhone Duo fold/unfold)
    var period: ExportPeriod = .sinceLast
    var customStartDate: Date
    var customEndDate: Date
    var phase: ExportPhase = .idle
    var pendingResult: ExportRunResult?
    var showShareSheet = false
    var showFolderPicker = false
    var showDestinationSheet = false
    var showShortcutsSheet = false
    var lastFolderPickToken = 0
    var toastMessage: String?
    var toastIsError = false
    var sidebarDestination: SidebarDestination? = .settings
    var compactPath: [SidebarDestination] = []
    var shouldPromptPermissionRefresh = false
    var showHealthAlreadyRequestedAlert = false
    var hasCustomizedMetricsInOnboarding = false
    var earliestHealthDate: Date? = nil
    var isLoadingEarliestDate = false

    private let defaults: UserDefaults
    private let iconApplier: (String?) -> Void
    private let exporter = HealthKitExporter()
    private var didAttemptAutoExportThisActivation = false
    private var toastTask: Task<Void, Never>?
    private var doneResetTask: Task<Void, Never>?
    private var backgroundTaskID: UIBackgroundTaskIdentifier = .invalid
    private var activeExportTask: Task<Void, Never>?
    private var activeExportRunID: UUID?
    private var isPreparingExport = false

    var l10n: L10n {
        L10n.resolve(preference: languagePreference)
    }

    var preferredColorScheme: ColorScheme? {
        switch displayMode {
        case .auto: return nil
        case .dark: return .dark
        case .light: return .light
        }
    }

    var hasSyncFolder: Bool {
        switch syncDestinationKind {
        case .iCloudContainer:
            return true
        case .customFolder:
            return syncFolderDisplayName != nil && SyncFolderManager.hasBookmark(defaults: defaults)
        case .manual:
            return false
        }
    }

    var resolvedWindowResult: Result<ResolvedExportWindow, DateRangeValidationError> {
        DateRangeValidator.resolveWindow(
            period: period,
            lastSuccessfulExportAt: lastSuccessfulExportAt,
            customStart: customStartDate,
            customEnd: customEndDate,
            earliestHealthSampleDate: earliestHealthDate
        )
    }

    var isCustomDateValid: Bool {
        if case .success = resolvedWindowResult {
            return true
        }
        return false
    }

    var estimatedDaysCount: Int {
        switch resolvedWindowResult {
        case let .success(win):
            return win.daysCount
        case .failure:
            return 0
        }
    }

    var estimatedArchiveSizeLabel: String {
        let hasWorkouts = selectedMetricIDs.contains("workout")
        let hasSleep = selectedMetricIDs.contains("HKCategoryTypeIdentifierSleepAnalysis")
        let hasRings = selectedMetricIDs.contains("activity_rings")
        let durationDays: Double?
        if case let .success(win) = resolvedWindowResult, win.isOverlap {
            durationDays = max(0.02, win.end.timeIntervalSince(win.start) / 86_400.0)
        } else {
            durationDays = nil
        }
        let bytes = DateRangeValidator.estimateArchiveSizeBytes(
            daysCount: estimatedDaysCount,
            selectedCount: selectedMetricIDs.count,
            totalCount: MetricCatalog.totalCount,
            includeGPX: includeGPX,
            hasWorkouts: hasWorkouts,
            hasSleep: hasSleep,
            hasRings: hasRings,
            durationDays: durationDays
        )
        return DateRangeValidator.formatByteSize(bytes)
    }

    var isSinceLastFresh: Bool {
        period == .sinceLast && DateRangeValidator.isFreshExport(lastSuccessfulExportAt: lastSuccessfulExportAt)
    }

    var canExport: Bool {
        if isPreparingExport { return false }
        if case .running = phase { return false }
        return !selectedMetricIDs.isEmpty && isCustomDateValid
    }

    var hasPreviousExport: Bool {
        lastSuccessfulExportAt != nil
    }

    var showInlineGPXToggle: Bool {
        selectedMetricIDs.contains("workout") && estimatedDaysCount > DateRangeValidator.autoGPXMaxDays
    }

    var appVersionString: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.1.1"
    }

    var activeBrandIconAssetName: String {
        syncAppIconWithAccent ? accentTheme.brandIconAssetName : AccentTheme.orange.brandIconAssetName
    }

    init(
        defaults: UserDefaults = .standard,
        iconApplier: ((String?) -> Void)? = nil
    ) {
        self.defaults = defaults
        self.iconApplier = iconApplier ?? { targetName in
            guard UIApplication.shared.supportsAlternateIcons else { return }
            guard UIApplication.shared.alternateIconName != targetName else { return }
            UIApplication.shared.setAlternateIconName(targetName) { error in
                if let error {
                    #if DEBUG
                    print("Alternate icon update failed: \(error.localizedDescription)")
                    #endif
                }
            }
        }
        self.hasCompletedOnboarding = defaults.bool(forKey: Self.onboardingKey)
        let rawMode = defaults.string(forKey: Self.autoModeKey) ?? ""
        switch rawMode {
        case "enabled", "save":
            self.autoExportMode = .enabled
        default:
            self.autoExportMode = .disabled
        }
        self.languagePreference = LanguagePreference(rawValue: defaults.string(forKey: Self.languageKey) ?? "") ?? .system
        self.displayMode = DisplayMode(rawValue: defaults.string(forKey: Self.displayModeKey) ?? "") ?? .auto
        self.accentTheme = AccentTheme(rawValue: defaults.string(forKey: Self.accentThemeKey) ?? "") ?? .orange
        if defaults.object(forKey: Self.syncAppIconKey) != nil {
            self.syncAppIconWithAccent = defaults.bool(forKey: Self.syncAppIconKey)
        } else {
            self.syncAppIconWithAccent = true
        }

        if let savedMetrics = defaults.stringArray(forKey: Self.selectedMetricsKey), !savedMetrics.isEmpty {
            self.selectedMetricIDs = Set(savedMetrics)
        } else {
            self.selectedMetricIDs = MetricCatalog.defaultSelectedIDs
        }

        if defaults.object(forKey: Self.includeGPXKey) != nil {
            self.includeGPX = defaults.bool(forKey: Self.includeGPXKey)
        } else {
            self.includeGPX = true
        }
        self.gpxManualOverride = defaults.bool(forKey: Self.gpxManualKey)
        Self.applyPaginationFixBackfillIfNeeded(defaults: defaults)
        let savedLastExport = defaults.object(forKey: Self.lastExportKey) as? Date
        self.lastSuccessfulExportAt = savedLastExport
        self.period = savedLastExport == nil ? .allTime : .sinceLast
        self.exportHistory = Self.loadHistory(defaults: defaults)
        self.syncDestinationKind = SyncFolderManager.currentKind(defaults: defaults)
        self.syncFolderDisplayName = SyncFolderManager.savedDisplayName(defaults: defaults)

        let now = Date()
        let cal = Calendar.current
        self.customEndDate = now
        self.customStartDate = cal.date(byAdding: .day, value: -6, to: now) ?? now
    }

    func setPeriod(_ newPeriod: ExportPeriod) {
        if newPeriod == .sinceLast && !hasPreviousExport { return }
        period = newPeriod
        if case .done = phase {
            doneResetTask?.cancel()
            doneResetTask = nil
            phase = .idle
        }
        if newPeriod == .allTime && earliestHealthDate == nil {
            Task { await loadEarliestHealthDateIfNeeded() }
        }
    }

    func loadEarliestHealthDateIfNeeded() async {
        guard earliestHealthDate == nil, !isLoadingEarliestDate else { return }
        isLoadingEarliestDate = true
        defer { isLoadingEarliestDate = false }
        let found = await exporter.findEarliestSampleDate()
        earliestHealthDate = found
    }

    func updateCustomDates(start: Date, end: Date) {
        customStartDate = start
        customEndDate = end
    }

    func setIncludeGPXManually(_ value: Bool) {
        includeGPX = value
        gpxManualOverride = true
    }

    func setAccentTheme(_ theme: AccentTheme) {
        guard accentTheme != theme else { return }
        accentTheme = theme
        applyAppIconPreference()
    }

    func setSyncAppIconWithAccent(_ enabled: Bool) {
        guard syncAppIconWithAccent != enabled else { return }
        syncAppIconWithAccent = enabled
        applyAppIconPreference()
    }

    func applyAppIconPreference() {
        let targetName = syncAppIconWithAccent ? accentTheme.alternateIconName : nil
        iconApplier(targetName)
    }

    func toggleMetric(_ id: String) {
        hasCustomizedMetricsInOnboarding = true
        if selectedMetricIDs.contains(id) {
            selectedMetricIDs.remove(id)
        } else {
            selectedMetricIDs.insert(id)
            checkIfNewPermissionsNeeded(for: [id])
        }
    }

    func toggleCategory(_ category: MetricCategoryID) {
        hasCustomizedMetricsInOnboarding = true
        let defs = MetricCatalog.metrics(in: category)
        let ids = defs.map(\.id)
        let allOn = ids.allSatisfy { selectedMetricIDs.contains($0) }
        if allOn {
            selectedMetricIDs.subtract(ids)
        } else {
            selectedMetricIDs.formUnion(ids)
            checkIfNewPermissionsNeeded(for: Set(ids))
        }
    }

    func selectAllMetrics() {
        let allIDs = MetricCatalog.allMetricIDs
        selectedMetricIDs = allIDs
        gpxManualOverride = false
        includeGPX = true
        checkIfNewPermissionsNeeded(for: allIDs)
    }

    func resetMetrics() {
        hasCustomizedMetricsInOnboarding = true
        selectedMetricIDs = []
        includeGPX = false
        gpxManualOverride = true
    }

    private func checkIfNewPermissionsNeeded(for ids: Set<String>) {
        guard hasCompletedOnboarding else { return }
        let requested = Set(defaults.stringArray(forKey: Self.requestedCodesKey) ?? [])
        let needed = MetricCatalog.hkCodes(for: ids)
        if !needed.isSubset(of: requested) {
            shouldPromptPermissionRefresh = true
        }
    }

    func handleSettingsPermissionsTap() async {
        do {
            let status = try await exporter.authorizationRequestStatus(
                for: MetricCatalog.allMetricIDs,
                includeGPX: true
            )
            switch status {
            case .shouldRequest:
                await requestHealthKitPermissions(all: true, showConfirmationToast: true)
            case .unnecessary, .unknown:
                showHealthAlreadyRequestedAlert = true
            @unknown default:
                showHealthAlreadyRequestedAlert = true
            }
        } catch HealthKitExportError.healthDataUnavailable {
            showToast(l10n.toastHealthUnavailable, isError: true)
        } catch {
            showToast(error.localizedDescription, isError: true)
        }
    }

    func requestHealthKitPermissions(all: Bool, showConfirmationToast: Bool = true) async {
        let targetIDs = all ? MetricCatalog.allMetricIDs : selectedMetricIDs
        if all {
            selectedMetricIDs = MetricCatalog.allMetricIDs
        }
        do {
            try await exporter.requestAuthorization(for: targetIDs, includeGPX: includeGPX || all)
            var requested = Set(defaults.stringArray(forKey: Self.requestedCodesKey) ?? [])
            requested.formUnion(MetricCatalog.hkCodes(for: targetIDs))
            defaults.set(Array(requested).sorted(), forKey: Self.requestedCodesKey)
            if showConfirmationToast {
                showToast(l10n.toastAuthUpdated)
            }
        } catch HealthKitExportError.healthDataUnavailable {
            showToast(l10n.toastHealthUnavailable, isError: true)
        } catch {
            showToast(error.localizedDescription, isError: true)
        }
    }

    @discardableResult
    func selectICloudContainer() async -> Bool {
        let result = await Task.detached(priority: .userInitiated) {
            Result { try SyncFolderManager.enableICloudContainer() }
        }.value

        switch result {
        case let .success(displayName):
            syncDestinationKind = .iCloudContainer
            syncFolderDisplayName = displayName
            return true
        case .failure(SyncFolderError.iCloudUnavailable):
            showToast(l10n.toastICloudUnavailable, isError: true)
            return false
        case let .failure(error):
            showToast(error.localizedDescription, isError: true)
            return false
        }
    }

    func selectSyncFolder(url: URL) {
        do {
            syncFolderDisplayName = try SyncFolderManager.saveBookmark(for: url, defaults: defaults)
            syncDestinationKind = .customFolder
            lastFolderPickToken += 1
        } catch {
            showToast(error.localizedDescription, isError: true)
        }
    }

    func selectManualDelivery() {
        SyncFolderManager.setManual(defaults: defaults)
        syncDestinationKind = .manual
        syncFolderDisplayName = nil
    }

    func handleSceneBecameActive() {
        guard hasCompletedOnboarding else { return }
        guard !didAttemptAutoExportThisActivation else { return }
        didAttemptAutoExportThisActivation = true

        exportHistory = Self.loadHistory(defaults: defaults)
        let savedLastExport = defaults.object(forKey: Self.lastExportKey) as? Date
        if savedLastExport != lastSuccessfulExportAt {
            lastSuccessfulExportAt = savedLastExport
        }

        if case .running = phase {
            // Keep active staging files untouched
        } else {
            let activeURL = pendingResult?.archive.fileURL
            Task.detached(priority: .background) {
                SyncFolderManager.purgeOrphanedTempExports(excluding: activeURL)
            }
        }

        if lastSuccessfulExportAt == nil {
            if period == .sinceLast {
                period = .allTime
            }
            if period == .allTime && earliestHealthDate == nil {
                Task { await loadEarliestHealthDateIfNeeded() }
            }
            return
        }

        guard autoExportMode == .enabled else { return }
        if DateRangeValidator.isFreshExport(lastSuccessfulExportAt: lastSuccessfulExportAt) {
            return
        }
        period = .sinceLast
        Task {
            await startExport(auto: true, force: false)
        }
    }

    func handleSceneEnteredBackground() {
        didAttemptAutoExportThisActivation = false
    }

    func startExport(auto: Bool, force: Bool) async {
        guard !isPreparingExport else { return }
        if case .running = phase { return }
        guard !selectedMetricIDs.isEmpty else { return }

        if auto && !force && DateRangeValidator.isFreshExport(lastSuccessfulExportAt: lastSuccessfulExportAt) {
            return
        }

        if !auto {
            isPreparingExport = true
            defer { isPreparingExport = false }
            if let status = try? await exporter.authorizationRequestStatus(
                for: selectedMetricIDs,
                includeGPX: includeGPX
            ), status == .shouldRequest {
                if (try? await exporter.requestAuthorization(for: selectedMetricIDs, includeGPX: includeGPX)) != nil {
                    var requested = Set(defaults.stringArray(forKey: Self.requestedCodesKey) ?? [])
                    requested.formUnion(MetricCatalog.hkCodes(for: selectedMetricIDs))
                    defaults.set(Array(requested).sorted(), forKey: Self.requestedCodesKey)
                }
            }
            guard !Task.isCancelled else { return }
        }

        doneResetTask?.cancel()
        doneResetTask = nil
        cleanupPendingFile()
        pendingResult = nil
        let runID = UUID()
        activeExportRunID = runID
        phase = .running(stepIndex: 0, progress: 0.02)

        UIApplication.shared.isIdleTimerDisabled = true
        beginExportBackgroundTask()
        defer {
            UIApplication.shared.isIdleTimerDisabled = false
            endExportBackgroundTask()
            activeExportTask = nil
            if activeExportRunID == runID {
                activeExportRunID = nil
            }
        }

        let task = Task { @MainActor [weak self] in
            guard let self else { return }
            if self.period == .allTime && self.earliestHealthDate == nil {
                await self.loadEarliestHealthDateIfNeeded()
            }

            let window: ResolvedExportWindow
            switch self.resolvedWindowResult {
            case let .success(resolved):
                window = resolved
            case let .failure(validationError):
                self.phase = .failed(self.l10n.validationError(validationError))
                return
            }

            self.phase = .running(stepIndex: 0, progress: 0.05)

            do {
                let shortVersion = self.appVersionString
                let result = try await self.exporter.export(
                    start: window.start,
                    end: window.end,
                    selectedMetricIDs: self.selectedMetricIDs,
                    includeGPX: self.includeGPX,
                    isIncremental: window.isOverlap,
                    appVersion: shortVersion
                ) { [weak self] step, pct in
                    Task { @MainActor [weak self] in
                        guard let self,
                              self.activeExportRunID == runID,
                              case let .running(currentStep, currentProgress) = self.phase else { return }
                        if step < currentStep || (step == currentStep && pct < currentProgress) {
                            return
                        }
                        self.phase = .running(stepIndex: step, progress: pct)
                    }
                }

                try Task.checkCancellation()
                SyncFolderManager.applyFileProtection(to: result.archive.fileURL)
                SyncFolderManager.registerActiveTempURL(result.archive.fileURL)
                self.pendingResult = result
                if self.hasSyncFolder {
                    await self.savePendingToSyncFolder()
                } else {
                    let counts = result.archive.manifest.counts
                    self.phase = .done(
                        samples: counts.samples,
                        workouts: counts.workouts,
                        sizeBytes: result.archive.sizeBytes,
                        destination: self.l10n.statusDestManual,
                        fileURL: result.archive.fileURL
                    )
                    self.showShareSheet = true
                }
            } catch is CancellationError {
                self.cleanupPendingFile()
                self.pendingResult = nil
                self.phase = .idle
            } catch HealthKitExportError.healthDataUnavailable {
                self.phase = .failed(self.l10n.toastHealthUnavailable)
                self.recordFailedExport(
                    message: self.l10n.toastHealthUnavailable,
                    destination: self.syncFolderDisplayName ?? self.l10n.statusDestManual,
                    window: window
                )
                self.showToast(self.l10n.toastHealthUnavailable, isError: true)
            } catch HealthKitExportError.deviceLocked {
                self.phase = .failed(self.l10n.toastDeviceLocked)
                self.recordFailedExport(
                    message: self.l10n.toastDeviceLocked,
                    destination: self.syncFolderDisplayName ?? self.l10n.statusDestManual,
                    window: window
                )
                self.showToast(self.l10n.toastDeviceLocked, isError: true)
            } catch {
                self.phase = .failed(error.localizedDescription)
                self.recordFailedExport(
                    message: error.localizedDescription,
                    destination: self.syncFolderDisplayName ?? self.l10n.statusDestManual,
                    window: window
                )
                self.showToast(error.localizedDescription, isError: true)
            }
        }
        activeExportTask = task
        await withTaskCancellationHandler {
            await task.value
        } onCancel: {
            task.cancel()
        }
    }

    private func beginExportBackgroundTask() {
        endExportBackgroundTask()
        backgroundTaskID = UIApplication.shared.beginBackgroundTask(withName: "CorbaseSyncExport") { [weak self] in
            Task { @MainActor [weak self] in
                self?.handleBackgroundExpiration()
            }
        }
    }

    private func handleBackgroundExpiration() {
        activeExportTask?.cancel()
        endExportBackgroundTask()
    }

    private func endExportBackgroundTask() {
        guard backgroundTaskID != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundTaskID)
        backgroundTaskID = .invalid
    }

    func savePendingToSyncFolder() async {
        guard let result = pendingResult else { return }
        let sourceURL = result.archive.fileURL
        let filename = result.archive.filename

        let writeResult = await Task.detached(priority: .userInitiated) {
            Result { try SyncFolderManager.writeAtomically(sourceURL: sourceURL, filename: filename) }
        }.value

        switch writeResult {
        case .success:
            let dest = syncFolderDisplayName ?? "iCloud Drive"
            let counts = result.archive.manifest.counts
            recordSuccessfulExport(result: result, destination: dest)
            cleanupPendingFile()
            pendingResult = nil
            phase = .done(
                samples: counts.samples,
                workouts: counts.workouts,
                sizeBytes: result.archive.sizeBytes,
                destination: dest,
                fileURL: nil
            )
            scheduleDoneReset()
            showToast(l10n.toastSaved)
        case .failure(SyncFolderError.iCloudUnavailable):
            phase = .failed(l10n.toastICloudUnavailable)
            recordFailedExport(
                message: l10n.toastICloudUnavailable,
                destination: syncFolderDisplayName ?? "iCloud Drive",
                rangeStart: result.rangeStart,
                rangeEnd: result.rangeEnd
            )
            showToast(l10n.toastICloudUnavailable, isError: true)
        case .failure(SyncFolderError.missingBookmark):
            phase = .failed(l10n.toastFolderMissing)
            recordFailedExport(
                message: l10n.toastFolderMissing,
                destination: syncFolderDisplayName ?? l10n.statusDestManual,
                rangeStart: result.rangeStart,
                rangeEnd: result.rangeEnd
            )
            showToast(l10n.toastFolderMissing, isError: true)
        case .failure(SyncFolderError.accessDenied):
            phase = .failed(l10n.toastFolderAccessLost)
            recordFailedExport(
                message: l10n.toastFolderAccessLost,
                destination: syncFolderDisplayName ?? l10n.statusDestManual,
                rangeStart: result.rangeStart,
                rangeEnd: result.rangeEnd
            )
            showToast(l10n.toastFolderAccessLost, isError: true)
        case let .failure(error):
            phase = .failed(error.localizedDescription)
            recordFailedExport(
                message: error.localizedDescription,
                destination: syncFolderDisplayName ?? l10n.statusDestManual,
                rangeStart: result.rangeStart,
                rangeEnd: result.rangeEnd
            )
            showToast(error.localizedDescription, isError: true)
        }
    }

    func completeShare(completed: Bool, activityName: String?) {
        showShareSheet = false
        guard completed, let result = pendingResult else {
            cleanupPendingFile()
            pendingResult = nil
            if case .done = phase {
                doneResetTask?.cancel()
                doneResetTask = nil
                phase = .idle
            }
            return
        }
        let dest: String
        if let activityName, !activityName.isEmpty {
            dest = activityName
        } else {
            dest = l10n.statusDestManual
        }
        let counts = result.archive.manifest.counts
        recordSuccessfulExport(result: result, destination: dest)
        cleanupPendingFile()
        pendingResult = nil
        phase = .done(
            samples: counts.samples,
            workouts: counts.workouts,
            sizeBytes: result.archive.sizeBytes,
            destination: dest,
            fileURL: nil
        )
        scheduleDoneReset()
        showToast(l10n.toastShared)
    }

    private func scheduleDoneReset() {
        doneResetTask?.cancel()
        doneResetTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(2.8))
            guard !Task.isCancelled, let self else { return }
            if case .done = self.phase {
                self.phase = .idle
            }
            self.doneResetTask = nil
        }
    }

    private func recordSuccessfulExport(result: ExportRunResult, destination: String) {
        let now = Date()
        let wasFirstExport = (lastSuccessfulExportAt == nil)
        let exportedPeriod = period
        lastSuccessfulExportAt = result.rangeEnd
        let entry = ExportHistoryEntry(
            exportedAt: now,
            rangeLabel: exportedPeriod.rawValue,
            period: exportedPeriod,
            status: .succeeded,
            rangeStart: result.rangeStart,
            rangeEnd: result.rangeEnd,
            sampleCount: result.archive.manifest.counts.samples,
            workoutCount: result.archive.manifest.counts.workouts,
            sizeBytes: result.archive.sizeBytes,
            destination: destination
        )
        Self.appendHistoryEntry(entry, defaults: defaults)
        exportHistory = Self.loadHistory(defaults: defaults)
        if wasFirstExport {
            period = .sinceLast
        }
    }

    private func recordFailedExport(
        message: String,
        destination: String,
        window: ResolvedExportWindow
    ) {
        recordFailedExport(
            message: message,
            destination: destination,
            rangeStart: window.start,
            rangeEnd: window.end
        )
    }

    private func recordFailedExport(
        message: String,
        destination: String,
        rangeStart: Date?,
        rangeEnd: Date?
    ) {
        let entry = ExportHistoryEntry(
            exportedAt: Date(),
            rangeLabel: period.rawValue,
            period: period,
            status: .failed,
            errorMessage: message,
            rangeStart: rangeStart,
            rangeEnd: rangeEnd,
            sampleCount: 0,
            workoutCount: 0,
            sizeBytes: 0,
            destination: destination
        )
        Self.appendHistoryEntry(entry, defaults: defaults)
        exportHistory = Self.loadHistory(defaults: defaults)
    }

    private func cleanupPendingFile() {
        guard let url = pendingResult?.archive.fileURL else { return }
        SyncFolderManager.unregisterActiveTempURL(url)
        let fm = FileManager.default
        let tempRoot = fm.temporaryDirectory.resolvingSymlinksInPath().standardizedFileURL.path
        let parent = url.resolvingSymlinksInPath().standardizedFileURL.deletingLastPathComponent()
        if parent.lastPathComponent.hasPrefix("corbase-out-"),
           parent.deletingLastPathComponent().path == tempRoot {
            try? fm.removeItem(at: parent)
        } else {
            try? fm.removeItem(at: url)
        }
    }

    func showToast(_ message: String, isError: Bool = false) {
        toastTask?.cancel()
        toastIsError = isError
        toastMessage = message
        toastTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(2.8))
            guard !Task.isCancelled, let self else { return }
            self.toastMessage = nil
            self.toastTask = nil
        }
    }

    nonisolated static func applyPaginationFixBackfillIfNeeded(
        defaults: UserDefaults = .standard,
        now: Date = Date()
    ) {
        guard !defaults.bool(forKey: paginationBackfillKey) else { return }
        if let saved = defaults.object(forKey: lastExportKey) as? Date {
            let floor = Calendar.current.date(byAdding: .day, value: -paginationBackfillDays, to: now)
                ?? now.addingTimeInterval(-Double(paginationBackfillDays) * 86_400)
            if saved > floor {
                defaults.set(floor, forKey: lastExportKey)
            }
        }
        defaults.set(true, forKey: paginationBackfillKey)
    }

    nonisolated static func loadHistory(defaults: UserDefaults = .standard) -> [ExportHistoryEntry] {
        guard let data = defaults.data(forKey: historyKey) else { return [] }
        return (try? JSONDecoder().decode([ExportHistoryEntry].self, from: data)) ?? []
    }

    nonisolated static func appendHistoryEntry(_ entry: ExportHistoryEntry, defaults: UserDefaults = .standard) {
        var list = loadHistory(defaults: defaults)
        list.insert(entry, at: 0)
        if list.count > maxHistoryEntries {
            list = Array(list.prefix(maxHistoryEntries))
        }
        if let data = try? JSONEncoder().encode(list) {
            defaults.set(data, forKey: historyKey)
        }
    }
}
