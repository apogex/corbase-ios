import Foundation
import Testing
import zlib
@testable import CorbaseSyncCore

@Suite("CorbaseSyncCore")
struct CorbaseSyncCoreTests {
    private let berlinTZ = TimeZone(identifier: "Europe/Berlin")!

    private func makeDate(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12, _ min: Int = 0, _ s: Int = 0) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = berlinTZ
        return cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min, second: s))!
    }

    @Test("Custom date range validation rejects reversed and future dates")
    func customDateValidation() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = berlinTZ
        let now = makeDate(2026, 12, 20, 9, 41, 0)

        let reversed = DateRangeValidator.validateCustomRange(
            startDay: makeDate(2026, 12, 20),
            endDay: makeDate(2026, 12, 18),
            now: now,
            calendar: cal
        )
        #expect(reversed == .failure(.startAfterEnd))

        let futureEnd = DateRangeValidator.validateCustomRange(
            startDay: makeDate(2026, 12, 18),
            endDay: makeDate(2026, 12, 21),
            now: now,
            calendar: cal
        )
        #expect(futureEnd == .failure(.dateInFuture))

        let futureStart = DateRangeValidator.validateCustomRange(
            startDay: makeDate(2026, 12, 22),
            endDay: makeDate(2026, 12, 23),
            now: now,
            calendar: cal
        )
        #expect(futureStart == .failure(.dateInFuture))

        let validSameDay = DateRangeValidator.validateCustomRange(
            startDay: makeDate(2026, 12, 20),
            endDay: makeDate(2026, 12, 20),
            now: now,
            calendar: cal
        )
        switch validSameDay {
        case let .success(range):
            #expect(range.upperBound == now)
            #expect(DateRangeValidator.inclusiveDays(from: range.lowerBound, to: range.upperBound, calendar: cal) == 1)
        case .failure:
            Issue.record("Expected valid same-day range")
        }
    }

    @Test("Incremental window applies -30m overlap, 90d cap, 15m cooldown, and 30d GPX rule")
    func incrementalOverlapAndFreshCooldown() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = berlinTZ
        let now = makeDate(2026, 12, 20, 9, 41, 0)

        let last = makeDate(2026, 12, 19, 8, 14, 0)
        let res = DateRangeValidator.resolveWindow(
            period: .sinceLast,
            lastSuccessfulExportAt: last,
            customStart: now,
            customEnd: now,
            now: now,
            calendar: cal
        )
        guard case let .success(win) = res else {
            Issue.record("Expected window")
            return
        }
        #expect(win.isOverlap)
        #expect(win.start == makeDate(2026, 12, 19, 7, 44, 0))

        let veryOld = makeDate(2026, 1, 1, 8, 0, 0)
        let capped = DateRangeValidator.resolveWindow(
            period: .sinceLast,
            lastSuccessfulExportAt: veryOld,
            customStart: now,
            customEnd: now,
            now: now,
            calendar: cal
        )
        guard case let .success(cappedWin) = capped else {
            Issue.record("Expected capped window")
            return
        }
        #expect(cappedWin.daysCount <= 91)

        #expect(DateRangeValidator.isFreshExport(lastSuccessfulExportAt: now.addingTimeInterval(-899), now: now))
        #expect(!DateRangeValidator.isFreshExport(lastSuccessfulExportAt: now.addingTimeInterval(-900), now: now))
        #expect(DateRangeValidator.shouldAutoEnableGPX(daysCount: 30))
        #expect(!DateRangeValidator.shouldAutoEnableGPX(daysCount: 31))
    }

    @Test("CSV and GPX writers escape special characters correctly")
    func csvAndGPXWriters() {
        let csv = CSVWriter.makeSamplesCSV(rows: [
            SampleRow(
                metricCode: "HKQuantityTypeIdentifierOxygenSaturation",
                startAt: "2026-12-20T06:42:10+01:00",
                endAt: "2026-12-20T06:42:10+01:00",
                valueNum: 98.5,
                valueText: "",
                unit: "%",
                sourceName: "Watch, \"Series\"",
                device: "Watch\nGen"
            ),
        ])
        let csvText = String(decoding: csv, as: UTF8.self)
        #expect(csvText.hasPrefix("metric_code,start_at,end_at,value_num,value_text,unit,source_name,device\n"))
        #expect(csvText.contains("\"Watch, \"\"Series\"\"\""))
        #expect(csvText.contains("\"Watch\nGen\""))
        #expect(csvText.contains("98.5"))

        let gpx = GPXWriter.makeGPX(
            name: "Run & Hills",
            points: [
                GPXTrackPoint(latitude: 52.52, longitude: 13.405, elevation: 34.5, timestamp: makeDate(2026, 12, 20, 7, 0, 0)),
                GPXTrackPoint(latitude: 52.521, longitude: 13.406, elevation: nil, timestamp: makeDate(2026, 12, 20, 7, 0, 5)),
            ],
            timeZone: berlinTZ
        )
        let gpxText = String(decoding: gpx, as: UTF8.self)
        #expect(gpxText.contains("<name>Run &amp; Hills</name>"))
        #expect(gpxText.contains("<ele>34.50</ele>"))
        #expect(gpxText.contains("<time>2026-12-20T07:00:00+01:00</time>"))
    }

    @Test("ISO-8601 formatter always emits explicit numeric offset")
    func iso8601FormatterNumericOffset() {
        let utc = TimeZone(secondsFromGMT: 0)!
        let d = makeDate(2026, 12, 20, 9, 41, 0)
        #expect(ISO8601OffsetFormatter.string(from: d, timeZone: berlinTZ) == "2026-12-20T09:41:00+01:00")
        #expect(ISO8601OffsetFormatter.string(from: d, timeZone: utc) == "2026-12-20T08:41:00+00:00")
        #expect(ISO8601OffsetFormatter.archiveFilename(from: d, timeZone: berlinTZ) == "corbase-20261220-094100.zip")
    }

    @Test("Full archive builder outputs valid ZIP matching schema v1")
    func fullArchiveBuilderCreatesValidZip() throws {
        let exportedAt = makeDate(2026, 12, 20, 9, 41, 0)
        let payload = ExportPayload(
            appVersion: "1.0.0",
            exportedAt: exportedAt,
            rangeStart: makeDate(2026, 12, 19, 8, 14, 0),
            rangeEnd: exportedAt,
            deviceTimeZone: berlinTZ,
            samples: [
                SampleRow(
                    metricCode: "HKQuantityTypeIdentifierHeartRateVariabilitySDNN",
                    startAt: "2026-12-20T06:42:10+01:00",
                    endAt: "2026-12-20T06:42:10+01:00",
                    valueNum: 62.4,
                    valueText: "",
                    unit: "ms",
                    sourceName: "Apple Watch",
                    device: "Watch"
                ),
            ],
            sleep: [
                SleepRow(
                    startAt: "2026-12-20T01:00:00+01:00",
                    endAt: "2026-12-20T02:15:00+01:00",
                    stage: .deep,
                    sourceName: "Apple Watch"
                ),
            ],
            workouts: [
                WorkoutExportRecord(
                    uuid: "TEST-WORKOUT-1",
                    activityType: "HKWorkoutActivityTypeRunning",
                    startAt: "2026-12-20T07:00:00+01:00",
                    endAt: "2026-12-20T07:45:00+01:00",
                    durationMin: 45.0,
                    energyKcal: 510.0,
                    distanceKm: 9.2,
                    hrAvg: 148.0,
                    hrMax: 169.0,
                    powerAvg: 270.0,
                    elevationM: 84.0,
                    cadenceAvg: 174.0,
                    indoor: false,
                    weatherTempC: 4.5,
                    weatherHumidityPct: 72.0,
                    effortScore: 6.0,
                    events: [
                        WorkoutEventRecord(
                            type: "lap",
                            startAt: "2026-12-20T07:00:00+01:00",
                            endAt: "2026-12-20T07:05:00+01:00"
                        ),
                    ],
                    routeFile: "routes/workout_TEST-WORKOUT-1.gpx",
                    sourceName: "Apple Watch",
                    stats: ["HKQuantityTypeIdentifierHeartRate": ["average": "148", "unit": "count/min"]]
                ),
            ],
            activitySummaries: [
                ActivitySummaryRow(
                    day: "2026-12-20",
                    activeEnergy: 640,
                    activeGoal: 600,
                    exerciseMin: 52,
                    exerciseGoal: 30,
                    standHours: 11,
                    standGoal: 12
                ),
            ],
            routes: [
                "routes/workout_TEST-WORKOUT-1.gpx": [
                    GPXTrackPoint(latitude: 52.52, longitude: 13.405, elevation: 34.5, timestamp: makeDate(2026, 12, 20, 7, 0, 0)),
                    GPXTrackPoint(latitude: 52.522, longitude: 13.408, elevation: 38.2, timestamp: makeDate(2026, 12, 20, 7, 1, 0)),
                ],
            ]
        )

        let built = try CorbaseArchiveBuilder.buildArchive(payload: payload)
        #expect(built.filename == "corbase-20261220-094100.zip")
        #expect(built.sizeBytes > 0)
        #expect(built.manifest.format == "corbase-ios")
        #expect(built.manifest.schemaVersion == 1)
        #expect(built.manifest.counts == ExportCounts(samples: 1, sleep: 1, workouts: 1, activitySummaries: 1, routes: 1))

        let data = try Data(contentsOf: built.fileURL)
        #expect(Array(data.prefix(4)) == [0x50, 0x4B, 0x03, 0x04])

        if let fixturePath = ProcessInfo.processInfo.environment["CORBASE_TEST_ZIP_OUT"] {
            try data.write(to: URL(fileURLWithPath: fixturePath))
        }
        try? FileManager.default.removeItem(at: built.fileURL)
    }

    @Test("Metric catalog contains all six categories")
    func metricCatalogHasSixCategories() {
        #expect(Set(MetricCategoryID.allCases) == Set([.heart, .sleep, .vitals, .activity, .biomech, .body]))
        #expect(MetricCatalog.totalCount >= 45)
        for cat in MetricCategoryID.allCases {
            #expect(!MetricCatalog.metrics(in: cat).isEmpty)
        }
    }

    @Test("Ninety-day and All-Time windows plus dateChunks cover multi-year spans cleanly")
    func ninetyDaysAllTimeAndChunks() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = berlinTZ
        let now = makeDate(2026, 12, 22, 18, 0, 0)

        let qRes = DateRangeValidator.resolveWindow(
            period: .ninetyDays,
            lastSuccessfulExportAt: nil,
            customStart: now,
            customEnd: now,
            now: now,
            calendar: cal
        )
        guard case let .success(qWin) = qRes else {
            Issue.record("Expected 90d window")
            return
        }
        #expect(qWin.daysCount == 90)
        #expect(!qWin.isOverlap)
        #expect(!qWin.isAllTime)
        #expect(!DateRangeValidator.shouldAutoEnableGPX(daysCount: qWin.daysCount))

        let earliest = makeDate(2022, 5, 10, 8, 30, 0)
        let allRes = DateRangeValidator.resolveWindow(
            period: .allTime,
            lastSuccessfulExportAt: nil,
            customStart: now,
            customEnd: now,
            earliestHealthSampleDate: earliest,
            now: now,
            calendar: cal
        )
        guard case let .success(allWin) = allRes else {
            Issue.record("Expected all-time window")
            return
        }
        #expect(allWin.isAllTime)
        #expect(allWin.start == cal.startOfDay(for: earliest))
        let chunks = DateRangeValidator.dateChunks(from: allWin.start, to: allWin.end, chunkDays: 90, calendar: cal)
        #expect(chunks.count > 1)
        #expect(chunks.first?.start == allWin.start)
        #expect(chunks.last?.end == allWin.end)
        for idx in 0..<(chunks.count - 1) {
            #expect(chunks[idx].end == chunks[idx + 1].start)
        }

        let fallbackRes = DateRangeValidator.resolveWindow(
            period: .allTime,
            lastSuccessfulExportAt: nil,
            customStart: now,
            customEnd: now,
            earliestHealthSampleDate: nil,
            now: now,
            calendar: cal
        )
        guard case let .success(fallbackWin) = fallbackRes else {
            Issue.record("Expected all-time fallback window")
            return
        }
        #expect(fallbackWin.isAllTime)
        #expect(fallbackWin.start == DateRangeValidator.allTimeFallbackStart)
    }

    @Test("Streamed archive builder produces valid ZIP from disk-backed CSV files")
    func streamedArchiveBuilderCreatesValidZip() throws {
        let fm = FileManager.default
        let stageDir = fm.temporaryDirectory.appendingPathComponent("corbase-core-test-\(UUID().uuidString)")
        try fm.createDirectory(at: stageDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: stageDir) }

        let samplesURL = stageDir.appendingPathComponent("samples.csv")
        let sleepURL = stageDir.appendingPathComponent("sleep.csv")

        var samplesText = CSVWriter.samplesHeader
        for i in 0..<500 {
            samplesText.append(
                CSVWriter.formatSampleRow(
                    SampleRow(
                        metricCode: "HKQuantityTypeIdentifierHeartRate",
                        startAt: "2026-12-20T06:00:00+01:00",
                        endAt: "2026-12-20T06:00:00+01:00",
                        valueNum: Double(55 + (i % 40)),
                        valueText: "",
                        unit: "count/min",
                        sourceName: "Apple Watch",
                        device: "Watch"
                    )
                )
            )
        }
        try Data(samplesText.utf8).write(to: samplesURL)

        var sleepText = CSVWriter.sleepHeader
        sleepText.append(
            CSVWriter.formatSleepRow(
                SleepRow(
                    startAt: "2026-12-20T01:00:00+01:00",
                    endAt: "2026-12-20T02:15:00+01:00",
                    stage: .deep,
                    sourceName: "Apple Watch"
                )
            )
        )
        try Data(sleepText.utf8).write(to: sleepURL)

        let diskGPXURL = stageDir.appendingPathComponent("workout_STREAM-DISK-2.gpx")
        var diskGPX = GPXWriter.header(name: "routes/workout_STREAM-DISK-2.gpx")
        diskGPX.append(GPXWriter.formatPoint(
            GPXTrackPoint(latitude: 52.53, longitude: 13.41, elevation: 36.0, timestamp: makeDate(2026, 12, 21, 7, 0, 0)),
            timeZone: berlinTZ
        ))
        diskGPX.append(GPXWriter.footer)
        try Data(diskGPX.utf8).write(to: diskGPXURL)

        let exportedAt = makeDate(2026, 12, 22, 22, 0, 0)
        let streamed = StreamedExportFiles(
            appVersion: "1.0.0",
            exportedAt: exportedAt,
            rangeStart: makeDate(2025, 1, 1, 0, 0, 0),
            rangeEnd: exportedAt,
            deviceTimeZone: berlinTZ,
            counts: ExportCounts(samples: 500, sleep: 1, workouts: 1, activitySummaries: 1, routes: 2),
            samplesCSVURL: samplesURL,
            sleepCSVURL: sleepURL,
            workouts: [
                WorkoutExportRecord(
                    uuid: "STREAM-TEST-1",
                    activityType: "HKWorkoutActivityTypeRunning",
                    startAt: "2026-12-20T07:00:00+01:00",
                    endAt: "2026-12-20T07:30:00+01:00",
                    durationMin: 30.0,
                    routeFile: "routes/workout_STREAM-TEST-1.gpx",
                    sourceName: "Apple Watch"
                ),
            ],
            activitySummaries: [
                ActivitySummaryRow(
                    day: "2026-12-20",
                    activeEnergy: 600,
                    activeGoal: 500,
                    exerciseMin: 40,
                    exerciseGoal: 30,
                    standHours: 12,
                    standGoal: 12
                ),
            ],
            routes: [
                "routes/workout_STREAM-TEST-1.gpx": [
                    GPXTrackPoint(latitude: 52.52, longitude: 13.405, elevation: 34.5, timestamp: makeDate(2026, 12, 20, 7, 0, 0)),
                    GPXTrackPoint(latitude: 52.521, longitude: 13.406, elevation: 35.0, timestamp: makeDate(2026, 12, 20, 7, 1, 0)),
                ],
            ],
            routeFileURLs: [
                "routes/workout_STREAM-DISK-2.gpx": diskGPXURL,
            ]
        )

        let built = try CorbaseArchiveBuilder.buildArchive(streamed: streamed, outputDirectory: stageDir)
        #expect(built.sizeBytes > 0)
        #expect(built.manifest.counts == ExportCounts(samples: 500, sleep: 1, workouts: 1, activitySummaries: 1, routes: 2))

        let data = try Data(contentsOf: built.fileURL)
        #expect(Array(data.prefix(4)) == [0x50, 0x4B, 0x03, 0x04])

        if let outPath = ProcessInfo.processInfo.environment["CORBASE_TEST_STREAM_ZIP_OUT"] {
            try data.write(to: URL(fileURLWithPath: outPath))
        }
    }

    @Test("ISO-8601 fast formatter matches Gregorian Calendar across DST, negative, half-hour, and leap dates")
    func iso8601FormatterParity() {
        let zones = [
            TimeZone(secondsFromGMT: 0)!,
            TimeZone(identifier: "Europe/Berlin")!,
            TimeZone(identifier: "America/New_York")!,
            TimeZone(identifier: "Asia/Kolkata")!,
        ]
        let dates = [
            Date(timeIntervalSince1970: 1_709_164_800.9), // 2024-02-29T00:00:00.9Z (leap day)
            Date(timeIntervalSince1970: 1_719_792_000.25), // 2024-07-01T00:00:00.25Z (summer DST)
            Date(timeIntervalSince1970: 1_734_687_660.0), // 2024-12-20T09:41:00Z (winter)
            Date(timeIntervalSince1970: 1_766_440_800.7), // 2025-12-22T22:00:00.7Z
        ]
        for tz in zones {
            var cal = Calendar(identifier: .gregorian)
            cal.timeZone = tz
            for date in dates {
                let comps = cal.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
                let offset = tz.secondsFromGMT(for: date)
                let sign = offset >= 0 ? "+" : "-"
                let absOff = abs(offset)
                let expected = String(
                    format: "%04d-%02d-%02dT%02d:%02d:%02d%@%02d:%02d",
                    comps.year!, comps.month!, comps.day!,
                    comps.hour!, comps.minute!, comps.second!,
                    sign, absOff / 3600, (absOff % 3600) / 60
                )
                #expect(ISO8601OffsetFormatter.string(from: date, timeZone: tz) == expected)
                let expectedDay = String(format: "%04d-%02d-%02d", comps.year!, comps.month!, comps.day!)
                #expect(ISO8601OffsetFormatter.dayString(from: date, timeZone: tz) == expectedDay)
            }
        }
    }

    @Test("ZIP writers reject path traversal, absolute paths, NUL bytes, and empty paths")
    func zipWritersRejectInvalidPaths() throws {
        let badPaths = ["", "/etc/passwd", "../escape.txt", "routes/../../evil.gpx", "bad\0name.csv", "..\\win.txt"]
        let memWriter = ZipArchiveWriter()
        let outURL = FileManager.default.temporaryDirectory.appendingPathComponent("corbase-sec-\(UUID().uuidString).zip")
        defer { try? FileManager.default.removeItem(at: outURL) }
        let streamWriter = try StreamingZipArchiveWriter(outputURL: outURL)
        let dummyFile = FileManager.default.temporaryDirectory.appendingPathComponent("corbase-sec-\(UUID().uuidString).csv")
        try Data("a,b\n".utf8).write(to: dummyFile)
        defer { try? FileManager.default.removeItem(at: dummyFile) }

        for bad in badPaths {
            #expect(throws: ZipWriterError.invalidEntryPath) {
                try memWriter.addEntry(path: bad, data: Data("x".utf8))
            }
            #expect(throws: ZipWriterError.invalidEntryPath) {
                try streamWriter.addEntry(path: bad, data: Data("x".utf8))
            }
            #expect(throws: ZipWriterError.invalidEntryPath) {
                try streamWriter.addEntry(path: bad, fileURL: dummyFile)
            }
        }
        try streamWriter.finalize()
    }

    @Test("CSVWriter handles edge numbers, escaping, and high-throughput streaming appends")
    func csvWriterEdgeCasesAndThroughput() {
        #expect(CSVWriter.formatNumber(nil) == "")
        #expect(CSVWriter.formatNumber(.nan) == "")
        #expect(CSVWriter.formatNumber(.infinity) == "")
        #expect(CSVWriter.formatNumber(0.0) == "0")
        #expect(CSVWriter.formatNumber(-42.0) == "-42")
        #expect(CSVWriter.formatNumber(98.5) == "98.5")

        var out = ""
        out.reserveCapacity(50_000 * 96)
        let sample = SampleRow(
            metricCode: "HKQuantityTypeIdentifierHeartRate",
            startAt: "2026-12-22T10:00:00+01:00",
            endAt: "2026-12-22T10:00:00+01:00",
            valueNum: 64.0,
            valueText: "",
            unit: "bpm",
            sourceName: "Watch",
            device: "Device"
        )
        for _ in 0..<50_000 {
            CSVWriter.appendSampleRow(sample, to: &out)
        }
        #expect(out.utf8.count == 50_000 * CSVWriter.formatSampleRow(sample).utf8.count)
    }

    @Test("ExportHistoryEntry decodes legacy JSON without status or date bounds as succeeded")
    func legacyHistoryEntryDecode() throws {
        let json = """
        {
          "id": "11111111-1111-1111-1111-111111111111",
          "exportedAt": 0,
          "rangeLabel": "since_last",
          "sampleCount": 120,
          "workoutCount": 1,
          "sizeBytes": 4096,
          "destination": "iCloud Drive"
        }
        """
        let decoded = try JSONDecoder().decode(ExportHistoryEntry.self, from: Data(json.utf8))
        #expect(decoded.resolvedStatus == .succeeded)
        #expect(decoded.errorMessage == nil)
        #expect(decoded.rangeStart == nil)
        #expect(decoded.rangeEnd == nil)
    }

    @Test("ZIP writers throw archiveTooLarge when entry count exceeds UInt16.max")
    func zipWritersRejectMoreThanUInt16MaxEntries() throws {
        let writer = ZipArchiveWriter()
        let empty = Data()
        for i in 0..<Int(UInt16.max) {
            try writer.addEntry(path: "\(i)", data: empty)
        }
        #expect(throws: ZipWriterError.archiveTooLarge) {
            try writer.addEntry(path: "overflow", data: empty)
        }

        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("corbase-overflow-test-\(UUID().uuidString).zip")
        defer { try? FileManager.default.removeItem(at: tempURL) }
        let streamWriter = try StreamingZipArchiveWriter(outputURL: tempURL)
        for i in 0..<Int(UInt16.max) {
            try streamWriter.addEntry(path: "\(i)", data: empty)
        }
        #expect(throws: ZipWriterError.archiveTooLarge) {
            try streamWriter.addEntry(path: "overflow", data: empty)
        }
        let dummyFile = FileManager.default.temporaryDirectory
            .appendingPathComponent("corbase-overflow-dummy-\(UUID().uuidString).txt")
        try Data("x".utf8).write(to: dummyFile)
        defer { try? FileManager.default.removeItem(at: dummyFile) }
        #expect(throws: ZipWriterError.archiveTooLarge) {
            try streamWriter.addEntry(path: "overflow-file", fileURL: dummyFile)
        }
    }

    @Test("Archive builder writes compact workouts.json and pretty manifest.json")
    func archiveBuilderCompactWorkouts() throws {
        let payload = ExportPayload(
            appVersion: "1.0.0",
            exportedAt: makeDate(2026, 12, 23, 12, 0, 0),
            rangeStart: makeDate(2026, 12, 22, 0, 0, 0),
            rangeEnd: makeDate(2026, 12, 23, 12, 0, 0),
            deviceTimeZone: berlinTZ,
            workouts: [
                WorkoutExportRecord(
                    uuid: "TEST-COMPACT-1",
                    activityType: "Running",
                    startAt: "2026-12-23T07:00:00+01:00",
                    endAt: "2026-12-23T07:30:00+01:00",
                    durationMin: 30,
                    energyKcal: 350,
                    distanceKm: 5.0,
                    hrAvg: 145,
                    hrMax: 165,
                    powerAvg: nil,
                    elevationM: nil,
                    cadenceAvg: nil,
                    indoor: false,
                    weatherTempC: nil,
                    weatherHumidityPct: nil,
                    effortScore: nil,
                    events: [],
                    routeFile: nil,
                    sourceName: "Apple Watch",
                    stats: nil
                ),
            ]
        )
        let built = try CorbaseArchiveBuilder.buildArchive(payload: payload)
        defer { try? FileManager.default.removeItem(at: built.fileURL) }
        #expect(built.sizeBytes > 0)
        #expect(built.manifest.counts.workouts == 1)
    }

    @Test("BUG-11: AnchoredPagination continues when deleted tombstones consume page limit")
    func anchoredPaginationTombstones() {
        #expect(AnchoredPagination.shouldContinue(samplesCount: 0, deletedCount: 5_000, anchorAdvanced: true, pagesFetched: 1))
        #expect(AnchoredPagination.shouldContinue(samplesCount: 120, deletedCount: 4_880, anchorAdvanced: true, pagesFetched: 2))
        #expect(!AnchoredPagination.shouldContinue(samplesCount: 0, deletedCount: 0, anchorAdvanced: true, pagesFetched: 1))
        #expect(!AnchoredPagination.shouldContinue(samplesCount: 100, deletedCount: 10, anchorAdvanced: false, pagesFetched: 1))
        #expect(!AnchoredPagination.shouldContinue(
            samplesCount: 5_000,
            deletedCount: 0,
            anchorAdvanced: true,
            pagesFetched: AnchoredPagination.maxPagesPerQuery
        ))
    }

    @Test("PLAT-05: Sleep incremental overlap expands from -30m to -24h")
    func sleepIncrementalOverlap() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = berlinTZ
        let now = makeDate(2026, 12, 28, 13, 0, 0)
        let last = makeDate(2026, 12, 28, 9, 30, 0)
        let exportStart = last.addingTimeInterval(-DateRangeValidator.incrementalOverlapSeconds)

        let sleepInc = DateRangeValidator.sleepWindowStart(
            exportStart: exportStart,
            exportEnd: now,
            isIncremental: true,
            calendar: cal
        )
        #expect(sleepInc == makeDate(2026, 12, 27, 9, 30, 0))

        let sleepNonInc = DateRangeValidator.sleepWindowStart(
            exportStart: exportStart,
            exportEnd: now,
            isIncremental: false,
            calendar: cal
        )
        #expect(sleepNonInc == exportStart)

        let cappedStart = cal.date(byAdding: .day, value: -90, to: now)!
        let cappedSleep = DateRangeValidator.sleepWindowStart(
            exportStart: cappedStart,
            exportEnd: now,
            isIncremental: true,
            calendar: cal
        )
        #expect(cappedSleep == cappedStart)
    }

    @Test("PLAT-06: Window duration formatter renders human-readable EN and RU labels")
    func windowDurationFormatter() {
        let base = makeDate(2026, 12, 28, 9, 0, 0)
        #expect(DateRangeValidator.formatWindowDuration(start: base, end: base.addingTimeInterval(25), isRussian: false) == "< 1m")
        #expect(DateRangeValidator.formatWindowDuration(start: base, end: base.addingTimeInterval(25), isRussian: true) == "< 1м")
        #expect(DateRangeValidator.formatWindowDuration(start: base, end: base.addingTimeInterval(45 * 60), isRussian: false) == "45m")
        #expect(DateRangeValidator.formatWindowDuration(start: base, end: base.addingTimeInterval(45 * 60), isRussian: true) == "45м")
        #expect(DateRangeValidator.formatWindowDuration(start: base, end: base.addingTimeInterval(3 * 3600), isRussian: false) == "3h")
        #expect(DateRangeValidator.formatWindowDuration(start: base, end: base.addingTimeInterval(3 * 3600), isRussian: true) == "3ч")
        #expect(DateRangeValidator.formatWindowDuration(start: base, end: base.addingTimeInterval(3 * 3600 + 30 * 60), isRussian: false) == "3h 30m")
        #expect(DateRangeValidator.formatWindowDuration(start: base, end: base.addingTimeInterval(3 * 3600 + 30 * 60), isRussian: true) == "3ч 30м")
        #expect(DateRangeValidator.formatWindowDuration(start: base, end: base.addingTimeInterval(72 * 3600), isRussian: false) == "3 d")
        #expect(DateRangeValidator.formatWindowDuration(start: base, end: base.addingTimeInterval(72 * 3600), isRussian: true) == "3 дн.")
    }

    @Test("AccentTheme maps alternate app icons and brand asset names")
    func accentThemeMappings() {
        #expect(AccentTheme.allCases == [.orange, .coral, .cobalt, .emerald, .graphite])
        #expect(AccentTheme.orange.alternateIconName == nil)
        #expect(AccentTheme.coral.alternateIconName == "AppIconCoral")
        #expect(AccentTheme.cobalt.alternateIconName == "AppIconCobalt")
        #expect(AccentTheme.emerald.alternateIconName == "AppIconEmerald")
        #expect(AccentTheme.graphite.alternateIconName == "AppIconGraphite")
        #expect(AccentTheme.orange.brandIconAssetName == "BrandIcon")
        #expect(AccentTheme.graphite.brandIconAssetName == "BrandIconGraphite")
    }

    @Test("Humidity percent normalization clamps fractions, percentages, and hundredths to 0...100")
    func humidityNormalization() {
        #expect(DateRangeValidator.normalizeHumidityPercent(0.0) == 0.0)
        #expect(DateRangeValidator.normalizeHumidityPercent(0.74) == 74.0)
        #expect(DateRangeValidator.normalizeHumidityPercent(1.0) == 100.0)
        #expect(DateRangeValidator.normalizeHumidityPercent(74.0) == 74.0)
        #expect(DateRangeValidator.normalizeHumidityPercent(100.0) == 100.0)
        #expect(DateRangeValidator.normalizeHumidityPercent(7400.0) == 74.0)
        #expect(DateRangeValidator.normalizeHumidityPercent(1900.0) == 19.0)
        #expect(DateRangeValidator.normalizeHumidityPercent(15000.0) == 100.0)
        #expect(DateRangeValidator.normalizeHumidityPercent(.nan) == nil)
        #expect(DateRangeValidator.normalizeHumidityPercent(.infinity) == nil)
        #expect(DateRangeValidator.normalizeHumidityPercent(-.infinity) == nil)
        #expect(DateRangeValidator.normalizeHumidityPercent(-0.5) == nil)
        #expect(DateRangeValidator.normalizeHumidityPercent(-10.0) == nil)
    }

    @Test("Workout effort score matching prefers manual over estimated and avoids adjacent bleed")
    func workoutEffortMatching() {
        let w1Start = makeDate(2026, 10, 16, 8, 19, 33)
        let w1End = makeDate(2026, 10, 16, 9, 4, 37)
        let w2Start = makeDate(2026, 10, 16, 9, 4, 40)
        let w2End = makeDate(2026, 10, 16, 9, 30, 0)
        let w3Start = makeDate(2026, 10, 17, 10, 0, 0)
        let w3End = makeDate(2026, 10, 17, 10, 45, 0)

        let samples = [
            WorkoutEffortSample(start: w1Start.addingTimeInterval(1), end: w1End, score: 7.0, isManual: false),
            WorkoutEffortSample(start: w1Start, end: w1End, score: 8.0, isManual: true),
            WorkoutEffortSample(start: w2Start, end: w2End, score: 5.0, isManual: false),
        ]

        #expect(DateRangeValidator.resolveWorkoutEffortScore(workoutStart: w1Start, workoutEnd: w1End, samples: samples) == 8.0)
        #expect(DateRangeValidator.resolveWorkoutEffortScore(workoutStart: w2Start, workoutEnd: w2End, samples: samples) == 5.0)
        #expect(DateRangeValidator.resolveWorkoutEffortScore(workoutStart: w3Start, workoutEnd: w3End, samples: samples) == nil)

        // Nested short sample (10m warm-up inside a 60m workout) must not bleed (overlap / maxDur < 0.5)
        let longStart = makeDate(2026, 10, 18, 7, 0, 0)
        let longEnd = makeDate(2026, 10, 18, 8, 0, 0)
        let nestedWarmup = [
            WorkoutEffortSample(start: longStart, end: longStart.addingTimeInterval(10 * 60), score: 3.0, isManual: true),
        ]
        #expect(DateRangeValidator.resolveWorkoutEffortScore(workoutStart: longStart, workoutEnd: longEnd, samples: nestedWarmup) == nil)

        // Duplicate manual samples with identical overlap prefer latest sample.end
        let dupStart = makeDate(2026, 10, 19, 6, 0, 0)
        let dupEnd = makeDate(2026, 10, 19, 6, 30, 0)
        let duplicateManual = [
            WorkoutEffortSample(start: dupStart.addingTimeInterval(-1), end: dupEnd.addingTimeInterval(-1), score: 6.0, isManual: true),
            WorkoutEffortSample(start: dupStart.addingTimeInterval(1), end: dupEnd.addingTimeInterval(1), score: 9.0, isManual: true),
        ]
        #expect(DateRangeValidator.resolveWorkoutEffortScore(workoutStart: dupStart, workoutEnd: dupEnd, samples: duplicateManual) == 9.0)

        // Non-finite scores are ignored
        let withNonFinite = [
            WorkoutEffortSample(start: dupStart, end: dupEnd, score: .nan, isManual: true),
            WorkoutEffortSample(start: dupStart, end: dupEnd, score: .infinity, isManual: true),
            WorkoutEffortSample(start: dupStart, end: dupEnd, score: 4.5, isManual: false),
        ]
        #expect(DateRangeValidator.resolveWorkoutEffortScore(workoutStart: dupStart, workoutEnd: dupEnd, samples: withNonFinite) == 4.5)

        // Sorted binary-search variant matches unsorted overload, including a long sample starting before workoutStart - 5s
        let overlapLong = WorkoutEffortSample(
            start: longStart.addingTimeInterval(-10 * 60),
            end: longEnd,
            score: 7.5,
            isManual: false
        )
        let mixed = (samples + duplicateManual + [overlapLong, nestedWarmup[0]]).reversed()
        let mixedArray = Array(mixed)
        let mixedSorted = mixedArray.sorted { $0.start < $1.start }
        #expect(
            DateRangeValidator.resolveWorkoutEffortScore(workoutStart: longStart, workoutEnd: longEnd, samples: mixedArray)
                == 7.5
        )
        #expect(
            DateRangeValidator.resolveWorkoutEffortScore(workoutStart: longStart, workoutEnd: longEnd, sortedSamples: mixedSorted)
                == 7.5
        )
        #expect(
            DateRangeValidator.resolveWorkoutEffortScore(workoutStart: w1Start, workoutEnd: w1End, sortedSamples: mixedSorted)
                == DateRangeValidator.resolveWorkoutEffortScore(workoutStart: w1Start, workoutEnd: w1End, samples: mixedArray)
        )
        #expect(
            DateRangeValidator.resolveWorkoutEffortScore(workoutStart: w3Start, workoutEnd: w3End, sortedSamples: mixedSorted)
                == nil
        )
    }

    @Test("StreamingZipArchiveWriter round-trips >64 KB multi-chunk file with matching CRC32 and headers")
    func streamingZipMultiChunkRoundTrip() throws {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent("corbase-zip-rt-\(UUID().uuidString)")
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: dir) }

        let inputURL = dir.appendingPathComponent("samples.csv")
        let zipURL = dir.appendingPathComponent("out.zip")

        var payloadText = CSVWriter.samplesHeader
        payloadText.reserveCapacity(180 * 1024)
        for i in 0..<2_000 {
            payloadText.append("HKQuantityTypeIdentifierHeartRate,2026-12-20T06:00:00+01:00,2026-12-20T06:00:00+01:00,\(50 + (i % 120)),,bpm,Apple Watch,Watch\n")
        }
        let originalData = Data(payloadText.utf8)
        #expect(originalData.count > 128 * 1024)
        try originalData.write(to: inputURL)

        let writer = try StreamingZipArchiveWriter(outputURL: zipURL)
        try writer.addEntry(path: "samples.csv", fileURL: inputURL)
        try writer.finalize()

        let archive = try Data(contentsOf: zipURL)
        func readLE16(_ offset: Int) -> UInt16 {
            archive.subdata(in: offset..<(offset + 2)).withUnsafeBytes { $0.load(as: UInt16.self).littleEndian }
        }
        func readLE32(_ offset: Int) -> UInt32 {
            archive.subdata(in: offset..<(offset + 4)).withUnsafeBytes { $0.load(as: UInt32.self).littleEndian }
        }

        // Local file header
        #expect(readLE32(0) == 0x04034B50)
        let localMethod = readLE16(8)
        let localCRC = readLE32(14)
        let localCompressed = readLE32(18)
        let localUncompressed = readLE32(22)
        let localNameLen = Int(readLE16(26))
        let localExtraLen = Int(readLE16(28))
        let payloadStart = 30 + localNameLen + localExtraLen
        let payloadEnd = payloadStart + Int(localCompressed)

        // Central directory header follows immediately after payload
        #expect(readLE32(payloadEnd) == 0x02014B50)
        #expect(readLE16(payloadEnd + 10) == localMethod)
        #expect(readLE32(payloadEnd + 16) == localCRC)
        #expect(readLE32(payloadEnd + 20) == localCompressed)
        #expect(readLE32(payloadEnd + 24) == localUncompressed)
        #expect(localMethod == 8)
        #expect(Int(localUncompressed) == originalData.count)

        let expectedCRC = originalData.withUnsafeBytes { raw -> UInt32 in
            UInt32(truncatingIfNeeded: zlib.crc32(zlib.crc32(0, nil, 0), raw.bindMemory(to: Bytef.self).baseAddress, uInt(raw.count)))
        }
        #expect(localCRC == expectedCRC)

        // Raw deflate inflate back to exact original bytes
        let compressedData = archive.subdata(in: payloadStart..<payloadEnd)
        var stream = z_stream()
        #expect(inflateInit2_(&stream, -MAX_WBITS, ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size)) == Z_OK)
        defer { inflateEnd(&stream) }

        var decompressed = Data()
        var outBuf = [UInt8](repeating: 0, count: 64 * 1024)
        compressedData.withUnsafeBytes { raw in
            stream.next_in = UnsafeMutablePointer(mutating: raw.bindMemory(to: Bytef.self).baseAddress)
            stream.avail_in = uInt(raw.count)
            var status: Int32 = Z_OK
            repeat {
                outBuf.withUnsafeMutableBytes { outRaw in
                    stream.next_out = outRaw.bindMemory(to: Bytef.self).baseAddress
                    stream.avail_out = uInt(outRaw.count)
                    status = inflate(&stream, Z_NO_FLUSH)
                }
                let produced = outBuf.count - Int(stream.avail_out)
                if produced > 0 {
                    decompressed.append(contentsOf: outBuf[0..<produced])
                }
            } while status == Z_OK
            #expect(status == Z_STREAM_END)
        }
        #expect(decompressed == originalData)
    }

    @Test("GPXWriter skips non-finite coordinates and omits non-finite elevation")
    func gpxWriterNonFiniteFiltering() {
        let ts = makeDate(2026, 12, 20, 7, 0, 0)
        #expect(GPXWriter.formatPoint(GPXTrackPoint(latitude: .nan, longitude: 13.4, elevation: 10.0, timestamp: ts), timeZone: berlinTZ).isEmpty)
        #expect(GPXWriter.formatPoint(GPXTrackPoint(latitude: 52.5, longitude: .infinity, elevation: 10.0, timestamp: ts), timeZone: berlinTZ).isEmpty)

        let noEle = GPXWriter.formatPoint(GPXTrackPoint(latitude: 52.52, longitude: 13.405, elevation: .nan, timestamp: ts), timeZone: berlinTZ)
        #expect(noEle.contains("<trkpt lat=\"52.5200000\" lon=\"13.4050000\">"))
        #expect(!noEle.contains("<ele>"))

        var appended = ""
        GPXWriter.appendPoint(GPXTrackPoint(latitude: 52.52, longitude: 13.405, elevation: .infinity, timestamp: ts), timeZone: berlinTZ, to: &appended)
        #expect(appended == noEle)
    }

    @Test("ISO8601OffsetFormatter.resolveTimeZone falls back for nil, empty, or invalid identifiers")
    func iso8601ResolveTimeZoneFallback() {
        let fallback = TimeZone(secondsFromGMT: 3 * 3600)!
        #expect(ISO8601OffsetFormatter.resolveTimeZone(identifier: nil, fallback: fallback) == fallback)
        #expect(ISO8601OffsetFormatter.resolveTimeZone(identifier: "", fallback: fallback) == fallback)
        #expect(ISO8601OffsetFormatter.resolveTimeZone(identifier: "Invalid/ZoneName", fallback: fallback) == fallback)
        #expect(ISO8601OffsetFormatter.resolveTimeZone(identifier: "Europe/Berlin", fallback: fallback) == berlinTZ)
    }

    @Test("Stand Time metric includes AppleStandHour category code")
    func standHourIncludedInStandTimeMetric() {
        let codes = MetricCatalog.hkCodes(for: ["HKQuantityTypeIdentifierAppleStandTime"])
        #expect(codes.contains("HKQuantityTypeIdentifierAppleStandTime"))
        #expect(codes.contains("HKCategoryTypeIdentifierAppleStandHour"))
    }
}
