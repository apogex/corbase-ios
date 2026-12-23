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

    /// Atomically writes an archive into the configured sync destination using a hidden
    /// `.corbase-tmp-<uuid>` staging file followed by a rename into `corbase-YYYYMMDD-HHMMSS.zip`.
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
            let finalURL = docsURL.appendingPathComponent(filename)
            var coordError: NSError?
            var writeError: Error?
            let coordinator = NSFileCoordinator()
            coordinator.coordinate(writingItemAt: finalURL, options: .forReplacing, error: &coordError) { _ in
                do {
                    _ = try atomicCopyAndRename(sourceURL: sourceURL, into: docsURL, filename: filename)
                } catch {
                    writeError = error
                }
            }
            if let coordError { throw coordError }
            if let writeError { throw writeError }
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

            return try atomicCopyAndRename(sourceURL: sourceURL, into: folderURL, filename: filename)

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

    private static func atomicCopyAndRename(
        sourceURL: URL,
        into folderURL: URL,
        filename: String
    ) throws -> URL {
        let fm = FileManager.default
        let tempName = ".corbase-tmp-\(UUID().uuidString)"
        let tempDestURL = folderURL.appendingPathComponent(tempName)
        let finalDestURL = folderURL.appendingPathComponent(filename)

        defer {
            try? fm.removeItem(at: tempDestURL)
        }

        try fm.copyItem(at: sourceURL, to: tempDestURL)
        if fm.fileExists(atPath: finalDestURL.path) {
            try fm.removeItem(at: finalDestURL)
        }
        try fm.moveItem(at: tempDestURL, to: finalDestURL)
        applyFileProtection(to: finalDestURL)
        return finalDestURL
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

    private static func makeDisplayName(for url: URL) -> String {
        let path = url.path
        if path.contains("com~apple~CloudDocs") {
            let suffix = path.components(separatedBy: "com~apple~CloudDocs/").last ?? url.lastPathComponent
            let clean = suffix.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            return clean.isEmpty ? "iCloud Drive" : "iCloud Drive · \(clean.replacingOccurrences(of: "/", with: " / "))"
        }
        return url.lastPathComponent.isEmpty ? "Files" : url.lastPathComponent
    }
}
