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

public enum CorbaseArchiveBuilder {
    public static func buildArchive(
        payload: ExportPayload,
        outputDirectory: URL = FileManager.default.temporaryDirectory
    ) throws -> BuiltArchive {
        let filename = ISO8601OffsetFormatter.archiveFilename(
            from: payload.exportedAt,
            timeZone: payload.deviceTimeZone
        )
        let outputURL = outputDirectory.appendingPathComponent(filename)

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

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]

        let writer = ZipArchiveWriter()
        let manifestData = try encoder.encode(manifest)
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
            let json = try encoder.encode(payload.workouts)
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
    }
}
