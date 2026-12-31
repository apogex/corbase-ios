import AppIntents
import CorbaseSyncCore
import Foundation
import UniformTypeIdentifiers

enum ShortcutExportPeriod: String, AppEnum {
    case sinceLast
    case sevenDays
    case thirtyDays

    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Export Period")
    static let caseDisplayRepresentations: [ShortcutExportPeriod: DisplayRepresentation] = [
        .sinceLast: "Since Last Export",
        .sevenDays: "7 Days",
        .thirtyDays: "30 Days",
    ]

    var corePeriod: ExportPeriod {
        switch self {
        case .sinceLast: return .sinceLast
        case .sevenDays: return .sevenDays
        case .thirtyDays: return .thirtyDays
        }
    }
}

enum ShortcutDestination: String, AppEnum {
    case syncFolder
    case returnFile

    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Destination")
    static let caseDisplayRepresentations: [ShortcutDestination: DisplayRepresentation] = [
        .syncFolder: "Sync Folder",
        .returnFile: "Return File",
    ]
}

struct ExportHealthDataIntent: AppIntent {
    static let title: LocalizedStringResource = "Export Health Data to Corbase"
    static let description = IntentDescription(
        "Exports selected Health metrics into a local Corbase .zip archive. The archive contains personal health data; Return File passes it to the next action."
    )
    static let openAppWhenRun = false
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(title: "Period", default: .sinceLast)
    var period: ShortcutExportPeriod

    @Parameter(title: "Include GPX", default: true)
    var includeGPX: Bool

    @Parameter(title: "Destination", default: .syncFolder)
    var destination: ShortcutDestination

    func perform() async throws -> some IntentResult & ReturnsValue<IntentFile?> & ProvidesDialog {
        SyncFolderManager.purgeOrphanedTempExports()
        let defaults = UserDefaults.standard
        AppStore.applyPaginationFixBackfillIfNeeded(defaults: defaults)
        let lastExport = defaults.object(forKey: "lastSuccessfulExportAt") as? Date
        let now = Date()

        let windowResult = DateRangeValidator.resolveWindow(
            period: period.corePeriod,
            lastSuccessfulExportAt: lastExport,
            customStart: now,
            customEnd: now,
            now: now
        )
        guard case let .success(window) = windowResult else {
            return .result(value: nil, dialog: "Could not resolve export date range.")
        }

        let selectedIDs: Set<String>
        if let saved = defaults.stringArray(forKey: "selectedMetricIDs"), !saved.isEmpty {
            selectedIDs = Set(saved)
        } else {
            selectedIDs = MetricCatalog.defaultSelectedIDs
        }

        let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.1.1"
        let exporter = HealthKitExporter()

        do {
            let result = try await exporter.export(
                start: window.start,
                end: window.end,
                selectedMetricIDs: selectedIDs,
                includeGPX: includeGPX,
                isIncremental: window.isOverlap,
                appVersion: appVersion,
                progress: { _, _ in }
            )

            let sizeText = DateRangeValidator.formatByteSize(result.archive.sizeBytes)
            let counts = result.archive.manifest.counts
            let summary = "Exported \(counts.samples) samples and \(counts.workouts) workouts (\(sizeText))."

            let archiveURL = result.archive.fileURL
            let archiveFilename = result.archive.filename
            SyncFolderManager.registerActiveTempURL(archiveURL)
            var shouldCleanup = true
            defer {
                if shouldCleanup {
                    SyncFolderManager.unregisterActiveTempURL(archiveURL)
                    try? FileManager.default.removeItem(at: archiveURL)
                    let parent = archiveURL.resolvingSymlinksInPath().deletingLastPathComponent().standardizedFileURL
                    let tempRoot = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().standardizedFileURL.path
                    if parent.lastPathComponent.hasPrefix("corbase-out-"),
                       parent.deletingLastPathComponent().standardizedFileURL.path == tempRoot {
                        try? FileManager.default.removeItem(at: parent)
                    }
                }
            }

            if destination == .syncFolder {
                try await Task.detached(priority: .userInitiated) {
                    _ = try SyncFolderManager.writeAtomically(
                        sourceURL: archiveURL,
                        filename: archiveFilename
                    )
                }.value
                defaults.set(now, forKey: "lastSuccessfulExportAt")
                AppStore.appendHistoryEntry(
                    ExportHistoryEntry(
                        exportedAt: now,
                        rangeLabel: period.corePeriod.rawValue,
                        period: period.corePeriod,
                        sampleCount: counts.samples,
                        workoutCount: counts.workouts,
                        sizeBytes: result.archive.sizeBytes,
                        destination: "Shortcuts"
                    ),
                    defaults: defaults
                )
                return .result(value: nil, dialog: IntentDialog(stringLiteral: summary))
            } else {
                SyncFolderManager.applyFileProtection(to: archiveURL)
                let file = IntentFile(
                    fileURL: archiveURL,
                    filename: archiveFilename,
                    type: .zip
                )
                shouldCleanup = false
                return .result(value: file, dialog: IntentDialog(stringLiteral: summary))
            }
        } catch HealthKitExportError.deviceLocked {
            return .result(
                value: nil,
                dialog: "Device is locked. Unlock your device to export health data."
            )
        } catch SyncFolderError.iCloudUnavailable {
            return .result(
                value: nil,
                dialog: "iCloud Drive is unavailable. Enable iCloud Drive in Settings."
            )
        } catch SyncFolderError.missingBookmark, SyncFolderError.accessDenied {
            return .result(
                value: nil,
                dialog: "Sync folder is not linked or access expired. Open Corbase Sync to select it."
            )
        } catch {
            return .result(
                value: nil,
                dialog: IntentDialog(stringLiteral: "Export failed: \(error.localizedDescription)")
            )
        }
    }
}

struct CorbaseShortcutsProvider: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: ExportHealthDataIntent(),
            phrases: [
                "Export health data to \(.applicationName)",
                "Sync \(.applicationName)",
            ],
            shortTitle: "Export to Corbase",
            systemImageName: "arrow.up.doc"
        )
    }
}
