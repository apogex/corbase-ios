import Foundation

enum SyncDestinationKind: String, Codable, Sendable {
    case iCloudContainer
    case customFolder
    case manual
}

enum SyncFolderError: Error, Sendable {
    case missingBookmark
    case accessDenied
    case iCloudUnavailable
}

enum SyncFolderManager {
    static let iCloudContainerIdentifier = "iCloud.com.apogex.corbase.companion"
    static let iCloudDisplayName = "iCloud Drive"
    static let defaultTempPurgeTTL: TimeInterval = 30 * 60
    static let activeStageMarkerFilename = ".active"

    private static let kindKey = "syncDestinationKind"
    private static let bookmarkKey = "syncFolderBookmarkData"
    private static let displayNameKey = "syncFolderDisplayName"

    static func currentKind(defaults: UserDefaults = .standard) -> SyncDestinationKind {
        if let raw = defaults.string(forKey: kindKey), let kind = SyncDestinationKind(rawValue: raw) {
            return kind
        }
        return defaults.data(forKey: bookmarkKey) != nil ? .customFolder : .manual
    }

    /// Resolves and initializes the app's own public iCloud Documents container
    /// (`iCloud Drive / Corbase Sync` with the app's icon) without opening a folder picker.
    static func enableICloudContainer(defaults: UserDefaults = .standard) throws -> String {
        let docsURL = try resolveICloudDocumentsURL()
        let fm = FileManager.default
        if !fm.fileExists(atPath: docsURL.path) {
            try fm.createDirectory(at: docsURL, withIntermediateDirectories: true)
        }
        defaults.removeObject(forKey: bookmarkKey)
        defaults.set(SyncDestinationKind.iCloudContainer.rawValue, forKey: kindKey)
        defaults.set(iCloudDisplayName, forKey: displayNameKey)
        Task { @MainActor in
            ICloudSyncNudger.nudge()
        }
        return iCloudDisplayName
    }

    static func saveBookmark(for folderURL: URL, defaults: UserDefaults = .standard) throws -> String {
        let didAccess = folderURL.startAccessingSecurityScopedResource()
        defer {
            if didAccess {
                folderURL.stopAccessingSecurityScopedResource()
            }
        }
        let bookmark = try folderURL.bookmarkData(
            options: [],
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        )
        defaults.set(bookmark, forKey: bookmarkKey)
        defaults.set(SyncDestinationKind.customFolder.rawValue, forKey: kindKey)
        let display = makeDisplayName(for: folderURL)
        defaults.set(display, forKey: displayNameKey)
        return display
    }

    static func setManual(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: bookmarkKey)
        defaults.set(SyncDestinationKind.manual.rawValue, forKey: kindKey)
        defaults.removeObject(forKey: displayNameKey)
    }

    static func savedDisplayName(defaults: UserDefaults = .standard) -> String? {
        switch currentKind(defaults: defaults) {
        case .iCloudContainer:
            return iCloudDisplayName
        case .customFolder:
            return defaults.string(forKey: displayNameKey)
        case .manual:
            return nil
        }
    }

    static func hasBookmark(defaults: UserDefaults = .standard) -> Bool {
        defaults.data(forKey: bookmarkKey) != nil
    }

    /// Writes an archive to the configured sync destination using iCloud-native `setUbiquitous`
    /// + `NSMetadataQuery` wake-up for the ubiquity container, or `NSFileCoordinator` for custom folders.
    @discardableResult
    static func writeAtomically(
        sourceURL: URL,
        filename: String,
        defaults: UserDefaults = .standard
    ) throws -> URL {
        switch currentKind(defaults: defaults) {
        case .iCloudContainer:
            let docsURL = try resolveICloudDocumentsURL()
            let fm = FileManager.default
            if !fm.fileExists(atPath: docsURL.path) {
                try fm.createDirectory(at: docsURL, withIntermediateDirectories: true)
            }
            let localCopy = fm.temporaryDirectory.appendingPathComponent("corbase-upload-\(UUID().uuidString).zip")
            defer { try? fm.removeItem(at: localCopy) }
            try fm.copyItem(at: sourceURL, to: localCopy)
            applyFileProtection(to: localCopy)

            let finalURL = docsURL.appendingPathComponent(filename)
            if fm.fileExists(atPath: finalURL.path) {
                var delCoordError: NSError?
                var delError: Error?
                let delCoordinator = NSFileCoordinator()
                delCoordinator.coordinate(writingItemAt: finalURL, options: .forDeleting, error: &delCoordError) { coordinatedURL in
                    do {
                        if fm.fileExists(atPath: coordinatedURL.path) {
                            try fm.removeItem(at: coordinatedURL)
                        }
                    } catch {
                        delError = error
                    }
                }
                if let delCoordError { throw delCoordError }
                if let delError { throw delError }
            }

            try fm.setUbiquitous(true, itemAt: localCopy, destinationURL: finalURL)
            Task { @MainActor in
                ICloudSyncNudger.nudge()
            }
            return finalURL

        case .customFolder:
            guard let bookmarkData = defaults.data(forKey: bookmarkKey) else {
                throw SyncFolderError.missingBookmark
            }

            var isStale = false
            let folderURL = try URL(
                resolvingBookmarkData: bookmarkData,
                options: [],
                relativeTo: nil,
                bookmarkDataIsStale: &isStale
            )

            let accessed = folderURL.startAccessingSecurityScopedResource()
            guard accessed else {
                throw SyncFolderError.accessDenied
            }
            defer {
                folderURL.stopAccessingSecurityScopedResource()
            }

            if isStale {
                let refreshed = try folderURL.bookmarkData(
                    options: [],
                    includingResourceValuesForKeys: nil,
                    relativeTo: nil
                )
                defaults.set(refreshed, forKey: bookmarkKey)
            }

            let fm = FileManager.default
            let finalURL = folderURL.appendingPathComponent(filename)
            var coordError: NSError?
            var writeError: Error?
            let coordinator = NSFileCoordinator()
            coordinator.coordinate(writingItemAt: finalURL, options: .forReplacing, error: &coordError) { coordinatedURL in
                do {
                    if fm.fileExists(atPath: coordinatedURL.path) {
                        try fm.removeItem(at: coordinatedURL)
                    }
                    try fm.copyItem(at: sourceURL, to: coordinatedURL)
                    applyFileProtection(to: coordinatedURL)
                } catch {
                    writeError = error
                }
            }
            if let coordError { throw coordError }
            if let writeError { throw writeError }
            return finalURL

        case .manual:
            throw SyncFolderError.missingBookmark
        }
    }

    private static func resolveICloudDocumentsURL() throws -> URL {
        let fm = FileManager.default
        guard fm.ubiquityIdentityToken != nil,
              let containerURL = fm.url(forUbiquityContainerIdentifier: iCloudContainerIdentifier) else {
            throw SyncFolderError.iCloudUnavailable
        }
        return containerURL.appendingPathComponent("Documents", isDirectory: true)
    }

    static func applyFileProtection(to url: URL) {
        try? FileManager.default.setAttributes(
            [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
            ofItemAtPath: url.path
        )
    }

    static func purgeOrphanedTempExports(
        excluding activeURL: URL? = nil,
        olderThan ttl: TimeInterval = defaultTempPurgeTTL,
        now: Date = Date()
    ) {
        let fm = FileManager.default
        let tmp = fm.temporaryDirectory
        guard let items = try? fm.contentsOfDirectory(
            at: tmp,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return
        }
        let activePath = activeURL?.standardizedFileURL.path
        for item in items {
            let name = item.lastPathComponent
            let isZip = name.hasPrefix("corbase-") && name.hasSuffix(".zip")
            let isStage = name.hasPrefix("corbase-stage-")
            guard isZip || isStage else { continue }
            if let activePath, item.standardizedFileURL.path == activePath {
                continue
            }
            var latestMTime = (try? item.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
            if isStage {
                let markerURL = item.appendingPathComponent(activeStageMarkerFilename)
                if let markerAttrs = try? fm.attributesOfItem(atPath: markerURL.path),
                   let markerDate = markerAttrs[.modificationDate] as? Date {
                    if let current = latestMTime {
                        if markerDate > current { latestMTime = markerDate }
                    } else {
                        latestMTime = markerDate
                    }
                }
            }
            if let mtime = latestMTime, now.timeIntervalSince(mtime) < ttl {
                continue
            }
            try? fm.removeItem(at: item)
        }
    }

    static func makeDisplayName(for url: URL) -> String {
        let path = url.path
        let appContainerToken = "iCloud~com~apogex~corbase~companion"
        if path.contains(appContainerToken) {
            let afterContainer = path.components(separatedBy: "\(appContainerToken)/").last ?? ""
            let trimmed = afterContainer.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            if trimmed.isEmpty || trimmed == "Documents" {
                return "Corbase Sync"
            }
            if trimmed.hasPrefix("Documents/") {
                let sub = String(trimmed.dropFirst("Documents/".count))
                return sub.isEmpty ? "Corbase Sync" : "Corbase Sync / \(sub.replacingOccurrences(of: "/", with: " / "))"
            }
            return "Corbase Sync / \(trimmed.replacingOccurrences(of: "/", with: " / "))"
        }
        if path.contains("com~apple~CloudDocs") {
            let suffix = path.components(separatedBy: "com~apple~CloudDocs/").last ?? url.lastPathComponent
            let clean = suffix.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            return clean.isEmpty ? "iCloud Drive" : "iCloud Drive · \(clean.replacingOccurrences(of: "/", with: " / "))"
        }
        if let localized = (try? url.resourceValues(forKeys: [.localizedNameKey]))?.localizedName,
           !localized.isEmpty {
            if localized != "Documents" || url.lastPathComponent != "Documents" {
                return localized
            }
        }
        let display = FileManager.default.displayName(atPath: path)
        if !display.isEmpty && display != "Documents" {
            return display
        }
        return url.lastPathComponent.isEmpty ? "Files" : url.lastPathComponent
    }
}

/// Runs a brief one-shot `NSMetadataQuery` over the app's ubiquity container to wake up
/// the iCloud sync daemon (`bird`) immediately after creating or updating an export archive.
@MainActor
private enum ICloudSyncNudger {
    private static var activeQuery: NSMetadataQuery?
    private static var observer: NSObjectProtocol?
    private static var timeoutTask: Task<Void, Never>?

    static func nudge() {
        stop()

        let query = NSMetadataQuery()
        query.searchScopes = [NSMetadataQueryUbiquitousDocumentsScope]
        query.predicate = NSPredicate(format: "%K != NULL", NSMetadataItemFSNameKey)

        observer = NotificationCenter.default.addObserver(
            forName: .NSMetadataQueryDidFinishGathering,
            object: query,
            queue: .main
        ) { _ in
            Task { @MainActor in
                Self.stop()
            }
        }

        activeQuery = query
        query.start()

        timeoutTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            Self.stop()
        }
    }

    static func stop() {
        timeoutTask?.cancel()
        timeoutTask = nil
        if let observer {
            NotificationCenter.default.removeObserver(observer)
            self.observer = nil
        }
        if let activeQuery {
            activeQuery.stop()
            self.activeQuery = nil
        }
    }
}
