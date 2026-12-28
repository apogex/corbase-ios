import Foundation

public struct ExportPayload: Sendable {
    public let appVersion: String
    public let exportedAt: Date
    public let rangeStart: Date
    public let rangeEnd: Date
    public let deviceTimeZone: TimeZone
    public let samples: [SampleRow]
    public let sleep: [SleepRow]
    public let workouts: [WorkoutExportRecord]
    public let activitySummaries: [ActivitySummaryRow]
    public let routes: [String: [GPXTrackPoint]]

    public init(
        appVersion: String,
        exportedAt: Date = Date(),
        rangeStart: Date,
        rangeEnd: Date,
        deviceTimeZone: TimeZone = .current,
        samples: [SampleRow] = [],
        sleep: [SleepRow] = [],
        workouts: [WorkoutExportRecord] = [],
        activitySummaries: [ActivitySummaryRow] = [],
        routes: [String: [GPXTrackPoint]] = [:]
    ) {
        self.appVersion = appVersion
        self.exportedAt = exportedAt
        self.rangeStart = rangeStart
        self.rangeEnd = rangeEnd
        self.deviceTimeZone = deviceTimeZone
        self.samples = samples
        self.sleep = sleep
        self.workouts = workouts
        self.activitySummaries = activitySummaries
        self.routes = routes
    }
}

public struct BuiltArchive: Equatable, Sendable {
    public let fileURL: URL
    public let filename: String
    public let sizeBytes: Int
    public let manifest: ExportManifest

    public init(fileURL: URL, filename: String, sizeBytes: Int, manifest: ExportManifest) {
        self.fileURL = fileURL
        self.filename = filename
        self.sizeBytes = sizeBytes
        self.manifest = manifest
    }
}

public struct StreamedExportFiles: Sendable {
    public let appVersion: String
    public let exportedAt: Date
    public let rangeStart: Date
    public let rangeEnd: Date
    public let deviceTimeZone: TimeZone
    public let counts: ExportCounts
    public let samplesCSVURL: URL?
    public let sleepCSVURL: URL?
    public let workouts: [WorkoutExportRecord]
    public let activitySummaries: [ActivitySummaryRow]
    public let routes: [String: [GPXTrackPoint]]
    public let routeFileURLs: [String: URL]

    public init(
        appVersion: String,
        exportedAt: Date = Date(),
        rangeStart: Date,
        rangeEnd: Date,
        deviceTimeZone: TimeZone = .current,
        counts: ExportCounts,
        samplesCSVURL: URL? = nil,
        sleepCSVURL: URL? = nil,
        workouts: [WorkoutExportRecord] = [],
        activitySummaries: [ActivitySummaryRow] = [],
        routes: [String: [GPXTrackPoint]] = [:],
        routeFileURLs: [String: URL] = [:]
    ) {
        self.appVersion = appVersion
        self.exportedAt = exportedAt
        self.rangeStart = rangeStart
        self.rangeEnd = rangeEnd
        self.deviceTimeZone = deviceTimeZone
        self.counts = counts
        self.samplesCSVURL = samplesCSVURL
        self.sleepCSVURL = sleepCSVURL
        self.workouts = workouts
        self.activitySummaries = activitySummaries
        self.routes = routes
        self.routeFileURLs = routeFileURLs
    }
}

public enum CorbaseArchiveBuilder {
    public static func buildArchive(
        streamed: StreamedExportFiles,
        outputDirectory: URL = FileManager.default.temporaryDirectory
    ) throws -> BuiltArchive {
        let filename = ISO8601OffsetFormatter.archiveFilename(
            from: streamed.exportedAt,
            timeZone: streamed.deviceTimeZone
        )
        let runOutputDir = try makeUniqueOutputDirectory(under: outputDirectory)
        let outputURL = runOutputDir.appendingPathComponent(filename)

        let sortedRouteKeys = streamed.routes.keys.sorted()
        var nonEmptyRoutes: [(String, [GPXTrackPoint])] = []
        for key in sortedRouteKeys {
            if let pts = streamed.routes[key], !pts.isEmpty {
                nonEmptyRoutes.append((key, pts))
            }
        }
        let sortedRouteFileKeys = streamed.routeFileURLs.keys.sorted()
        let totalRoutes = nonEmptyRoutes.count + sortedRouteFileKeys.count

        let manifest = ExportManifest(
            schemaVersion: 1,
            format: "corbase-ios",
            appVersion: streamed.appVersion,
            exportedAt: ISO8601OffsetFormatter.string(from: streamed.exportedAt, timeZone: streamed.deviceTimeZone),
            rangeStart: ISO8601OffsetFormatter.string(from: streamed.rangeStart, timeZone: streamed.deviceTimeZone),
            rangeEnd: ISO8601OffsetFormatter.string(from: streamed.rangeEnd, timeZone: streamed.deviceTimeZone),
            deviceTZ: streamed.deviceTimeZone.identifier,
            counts: ExportCounts(
                samples: streamed.counts.samples,
                sleep: streamed.counts.sleep,
                workouts: streamed.workouts.count,
                activitySummaries: streamed.activitySummaries.count,
                routes: totalRoutes
            )
        )

        let manifestEncoder = JSONEncoder()
        manifestEncoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let compactEncoder = JSONEncoder()
        compactEncoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]

        do {
            let writer = try StreamingZipArchiveWriter(outputURL: outputURL)
            let manifestData = try manifestEncoder.encode(manifest)
            try writer.addEntry(path: "manifest.json", data: manifestData, modifiedAt: streamed.exportedAt)

            if streamed.counts.samples > 0, let samplesURL = streamed.samplesCSVURL {
                try writer.addEntry(path: "samples.csv", fileURL: samplesURL, modifiedAt: streamed.exportedAt)
            }

            if streamed.counts.sleep > 0, let sleepURL = streamed.sleepCSVURL {
                try writer.addEntry(path: "sleep.csv", fileURL: sleepURL, modifiedAt: streamed.exportedAt)
            }

            if !streamed.workouts.isEmpty {
                let json = try compactEncoder.encode(streamed.workouts)
                try writer.addEntry(path: "workouts.json", data: json, modifiedAt: streamed.exportedAt)
            }

            if !streamed.activitySummaries.isEmpty {
                let csv = CSVWriter.makeActivitySummariesCSV(rows: streamed.activitySummaries)
                try writer.addEntry(path: "activity_summaries.csv", data: csv, modifiedAt: streamed.exportedAt)
            }

            for (routeFile, points) in nonEmptyRoutes {
                let normalizedName = routeFile.hasPrefix("routes/") ? routeFile : "routes/\(routeFile)"
                let gpx = GPXWriter.makeGPX(
                    name: normalizedName,
                    points: points,
                    timeZone: streamed.deviceTimeZone
                )
                try writer.addEntry(path: normalizedName, data: gpx, modifiedAt: streamed.exportedAt)
            }

            for routeFile in sortedRouteFileKeys {
                guard let url = streamed.routeFileURLs[routeFile] else { continue }
                let normalizedName = routeFile.hasPrefix("routes/") ? routeFile : "routes/\(routeFile)"
                try writer.addEntry(path: normalizedName, fileURL: url, modifiedAt: streamed.exportedAt)
            }

            let sizeBytes = try writer.finalize()
            return BuiltArchive(
                fileURL: outputURL,
                filename: filename,
                sizeBytes: sizeBytes,
                manifest: manifest
            )
        } catch {
            try? FileManager.default.removeItem(at: outputURL)
            try? FileManager.default.removeItem(at: runOutputDir)
            throw error
        }
    }

    public static func buildArchive(
        payload: ExportPayload,
        outputDirectory: URL = FileManager.default.temporaryDirectory
    ) throws -> BuiltArchive {
        let filename = ISO8601OffsetFormatter.archiveFilename(
            from: payload.exportedAt,
            timeZone: payload.deviceTimeZone
        )
        let runOutputDir = try makeUniqueOutputDirectory(under: outputDirectory)
        let outputURL = runOutputDir.appendingPathComponent(filename)

        let sortedRouteKeys = payload.routes.keys.sorted()
        var nonEmptyRoutes: [(String, [GPXTrackPoint])] = []
        for key in sortedRouteKeys {
            if let pts = payload.routes[key], !pts.isEmpty {
                nonEmptyRoutes.append((key, pts))
            }
        }

        let manifest = ExportManifest(
            schemaVersion: 1,
            format: "corbase-ios",
            appVersion: payload.appVersion,
            exportedAt: ISO8601OffsetFormatter.string(from: payload.exportedAt, timeZone: payload.deviceTimeZone),
            rangeStart: ISO8601OffsetFormatter.string(from: payload.rangeStart, timeZone: payload.deviceTimeZone),
            rangeEnd: ISO8601OffsetFormatter.string(from: payload.rangeEnd, timeZone: payload.deviceTimeZone),
            deviceTZ: payload.deviceTimeZone.identifier,
            counts: ExportCounts(
                samples: payload.samples.count,
                sleep: payload.sleep.count,
                workouts: payload.workouts.count,
                activitySummaries: payload.activitySummaries.count,
                routes: nonEmptyRoutes.count
            )
        )

        let manifestEncoder = JSONEncoder()
        manifestEncoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let compactEncoder = JSONEncoder()
        compactEncoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]

        do {
            let writer = ZipArchiveWriter()
            let manifestData = try manifestEncoder.encode(manifest)
            try writer.addEntry(path: "manifest.json", data: manifestData, modifiedAt: payload.exportedAt)

            if !payload.samples.isEmpty {
                let csv = CSVWriter.makeSamplesCSV(rows: payload.samples)
                try writer.addEntry(path: "samples.csv", data: csv, modifiedAt: payload.exportedAt)
            }

            if !payload.sleep.isEmpty {
                let csv = CSVWriter.makeSleepCSV(rows: payload.sleep)
                try writer.addEntry(path: "sleep.csv", data: csv, modifiedAt: payload.exportedAt)
            }

            if !payload.workouts.isEmpty {
                let json = try compactEncoder.encode(payload.workouts)
                try writer.addEntry(path: "workouts.json", data: json, modifiedAt: payload.exportedAt)
            }

            if !payload.activitySummaries.isEmpty {
                let csv = CSVWriter.makeActivitySummariesCSV(rows: payload.activitySummaries)
                try writer.addEntry(path: "activity_summaries.csv", data: csv, modifiedAt: payload.exportedAt)
            }

            for (routeFile, points) in nonEmptyRoutes {
                let normalizedName = routeFile.hasPrefix("routes/") ? routeFile : "routes/\(routeFile)"
                let gpx = GPXWriter.makeGPX(
                    name: normalizedName,
                    points: points,
                    timeZone: payload.deviceTimeZone
                )
                try writer.addEntry(path: normalizedName, data: gpx, modifiedAt: payload.exportedAt)
            }

            let sizeBytes = try writer.finalize(to: outputURL)
            return BuiltArchive(
                fileURL: outputURL,
                filename: filename,
                sizeBytes: sizeBytes,
                manifest: manifest
            )
        } catch {
            try? FileManager.default.removeItem(at: outputURL)
            try? FileManager.default.removeItem(at: runOutputDir)
            throw error
        }
    }

    private static func makeUniqueOutputDirectory(under baseDirectory: URL) throws -> URL {
        let fm = FileManager.default
        let runDir = baseDirectory.appendingPathComponent("corbase-out-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: runDir, withIntermediateDirectories: true)
        #if os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)
        try? fm.setAttributes(
            [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
            ofItemAtPath: runDir.path
        )
        #endif
        return runDir
    }
}
