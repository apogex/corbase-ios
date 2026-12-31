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
    case invalidFilename
}

enum SyncFolderManager {
    static let iCloudContainerIdentifier = "iCloud.com.apogex.corbase.companion"
    static let iCloudDisplayName = "iCloud Drive"
    static let defaultTempPurgeTTL: TimeInterval = 30 * 60
    static let activeStageMarkerFilename = ".active"

    private static let kindKey = "syncDestinationKind"
    private static let bookmarkKey = "syncFolderBookmarkData"
    private static let displayNameKey = "syncFolderDisplayName"
    private static let activeTempRegistry = ActiveTempRegistry()

    static func registerActiveTempURL(_ url: URL) {
        activeTempRegistry.insert(url.resolvingSymlinksInPath().standardizedFileURL.path)
    }

    static func unregisterActiveTempURL(_ url: URL) {
        activeTempRegistry.remove(url.resolvingSymlinksInPath().standardizedFileURL.path)
    }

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
        guard !filename.isEmpty,
              filename != ".",
              filename != "..",
              !filename.contains("/"),
              !filename.contains("\\"),
              !filename.utf8.contains(0) else {
            throw SyncFolderError.invalidFilename
        }

        switch currentKind(defaults: defaults) {
        case .iCloudContainer:
            let docsURL = try resolveICloudDocumentsURL()
            let fm = FileManager.default
            if !fm.fileExists(atPath: docsURL.path) {
                try fm.createDirectory(at: docsURL, withIntermediateDirectories: true)
            }
            let finalURL = docsURL.appendingPathComponent(filename)
            if fm.fileExists(atPath: finalURL.path) {
                try replaceFileAtomically(at: finalURL, from: sourceURL)
            } else {
                let localCopy = fm.temporaryDirectory.appendingPathComponent("corbase-upload-\(UUID().uuidString).zip")
                defer { try? fm.removeItem(at: localCopy) }
                try fm.copyItem(at: sourceURL, to: localCopy)
                applyFileProtection(to: localCopy)
                try fm.setUbiquitous(true, itemAt: localCopy, destinationURL: finalURL)
            }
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

            if isStale,
               let refreshed = try? folderURL.bookmarkData(
                   options: [],
                   includingResourceValuesForKeys: nil,
                   relativeTo: nil
               ) {
                defaults.set(refreshed, forKey: bookmarkKey)
            }

            let finalURL = folderURL.appendingPathComponent(filename)
            try replaceFileAtomically(at: finalURL, from: sourceURL)
            return finalURL

        case .manual:
            throw SyncFolderError.missingBookmark
        }
    }

    private static func replaceFileAtomically(at finalURL: URL, from sourceURL: URL) throws {
        let fm = FileManager.default
        var coordError: NSError?
        var writeError: Error?
        let coordinator = NSFileCoordinator()
        coordinator.coordinate(writingItemAt: finalURL, options: .forReplacing, error: &coordError) { coordinatedURL in
            let tempURL = coordinatedURL
                .deletingLastPathComponent()
                .appendingPathComponent(".corbase-tmp-\(UUID().uuidString).zip")
            do {
                try fm.copyItem(at: sourceURL, to: tempURL)
                applyFileProtection(to: tempURL)
                if fm.fileExists(atPath: coordinatedURL.path) {
                    _ = try fm.replaceItemAt(coordinatedURL, withItemAt: tempURL)
                } else {
                    try fm.moveItem(at: tempURL, to: coordinatedURL)
                }
            } catch {
                try? fm.removeItem(at: tempURL)
                writeError = error
            }
        }
        if let coordError { throw coordError }
        if let writeError { throw writeError }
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
        let tempRoot = tmp.resolvingSymlinksInPath().standardizedFileURL.path
        guard let items = try? fm.contentsOfDirectory(
            at: tmp,
            includingPropertiesForKeys: [.contentModificationDateKey, .isSymbolicLinkKey],
            options: [.skipsHiddenFiles]
        ) else {
            return
        }

        var protectedPaths = activeTempRegistry.snapshot()

        if let activeURL {
            protectedPaths.insert(activeURL.resolvingSymlinksInPath().standardizedFileURL.path)
        }
        for path in Array(protectedPaths) {
            let parent = URL(fileURLWithPath: path).resolvingSymlinksInPath().deletingLastPathComponent().standardizedFileURL
            if parent.lastPathComponent.hasPrefix("corbase-out-"),
               parent.deletingLastPathComponent().standardizedFileURL.path == tempRoot {
                protectedPaths.insert(parent.path)
            }
        }

        for item in items {
            if (try? item.resourceValues(forKeys: [.isSymbolicLinkKey]))?.isSymbolicLink == true {
                continue
            }
            let name = item.lastPathComponent
            let isZip = name.hasPrefix("corbase-") && name.hasSuffix(".zip")
            let isStage = name.hasPrefix("corbase-stage-")
            let isOutDir = name.hasPrefix("corbase-out-")
            guard isZip || isStage || isOutDir else { continue }
            let itemPath = item.resolvingSymlinksInPath().standardizedFileURL.path
            if protectedPaths.contains(itemPath) {
                continue
            }
            var latestMTime = (try? fm.attributesOfItem(atPath: item.path))?[.modificationDate] as? Date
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
    private static var generation: UInt64 = 0

    static func nudge() {
        stop()
        generation &+= 1
        let token = generation

        let query = NSMetadataQuery()
        query.searchScopes = [NSMetadataQueryUbiquitousDocumentsScope]
        query.predicate = NSPredicate(format: "%K != NULL", NSMetadataItemFSNameKey)

        observer = NotificationCenter.default.addObserver(
            forName: .NSMetadataQueryDidFinishGathering,
            object: query,
            queue: .main
        ) { _ in
            Task { @MainActor in
                Self.stopIfCurrent(token)
            }
        }

        activeQuery = query
        query.start()

        timeoutTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(5))
            Self.stopIfCurrent(token)
        }
    }

    private static func stopIfCurrent(_ token: UInt64) {
        guard token == generation else { return }
        stop()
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

private final class ActiveTempRegistry: @unchecked Sendable {
    private let lock = NSLock()
    private var paths: Set<String> = []

    func insert(_ path: String) {
        lock.lock()
        paths.insert(path)
        lock.unlock()
    }

    func remove(_ path: String) {
        lock.lock()
        paths.remove(path)
        lock.unlock()
    }

    func snapshot() -> Set<String> {
        lock.lock()
        defer { lock.unlock() }
        return paths
    }
}
