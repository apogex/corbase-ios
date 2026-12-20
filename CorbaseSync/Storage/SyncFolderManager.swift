import Foundation

enum SyncFolderError: Error, Sendable {
    case missingBookmark
    case accessDenied
}

enum SyncFolderManager {
    private static let bookmarkKey = "syncFolderBookmarkData"
    private static let displayNameKey = "syncFolderDisplayName"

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
        let display = makeDisplayName(for: folderURL)
        defaults.set(display, forKey: displayNameKey)
        return display
    }

    static func clearBookmark(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: bookmarkKey)
        defaults.removeObject(forKey: displayNameKey)
    }

    static func savedDisplayName(defaults: UserDefaults = .standard) -> String? {
        defaults.string(forKey: displayNameKey)
    }

    static func hasBookmark(defaults: UserDefaults = .standard) -> Bool {
        defaults.data(forKey: bookmarkKey) != nil
    }

    /// Atomically writes an archive into the bookmarked sync folder using a hidden
    /// `.corbase-tmp-<uuid>` staging file followed by a rename into `corbase-YYYYMMDD-HHMMSS.zip`.
    @discardableResult
    static func writeAtomically(
        sourceURL: URL,
        filename: String,
        defaults: UserDefaults = .standard
    ) throws -> URL {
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
        return finalDestURL
    }

    private static func makeDisplayName(for url: URL) -> String {
        let path = url.path
        if path.contains("com~apple~CloudDocs") {
            let suffix = path.components(separatedBy: "com~apple~CloudDocs/").last ?? url.lastPathComponent
            let clean = suffix.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            return clean.isEmpty ? "iCloud Drive" : "iCloud Drive / \(clean.replacingOccurrences(of: "/", with: " / "))"
        }
        return url.lastPathComponent.isEmpty ? "Files" : url.lastPathComponent
    }
}
