import CorbaseSyncCore
import CoreLocation
import Foundation
import HealthKit

enum HealthKitExportError: Error, Sendable {
    case healthDataUnavailable
    case deviceLocked
    case emptySelection
}

struct ExportRunResult: Equatable, Sendable {
    let archive: BuiltArchive
    let rangeStart: Date
    let rangeEnd: Date
}

final class HealthKitExporter: @unchecked Sendable {
    private static let pageLimit = 5_000
    private static let maxPhase0Concurrency = 4
    private static let denseQuantityCodes: Set<String> = [
        "HKQuantityTypeIdentifierHeartRate",
        "HKQuantityTypeIdentifierStepCount",
        "HKQuantityTypeIdentifierActiveEnergyBurned",
        "HKQuantityTypeIdentifierBasalEnergyBurned",
        "HKQuantityTypeIdentifierDistanceWalkingRunning",
        "HKQuantityTypeIdentifierDistanceCycling",
        "HKQuantityTypeIdentifierAppleExerciseTime",
        "HKQuantityTypeIdentifierWalkingSpeed",
        "HKQuantityTypeIdentifierWalkingStepLength",
        "HKQuantityTypeIdentifierRunningPower",
        "HKQuantityTypeIdentifierRunningSpeed",
    ]

    private let healthStore = HKHealthStore()

    func authorizationRequestStatus(
        for selectedMetricIDs: Set<String>,
        includeGPX: Bool
    ) async throws -> HKAuthorizationRequestStatus {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw HealthKitExportError.healthDataUnavailable
        }
        let hkCodes = MetricCatalog.hkCodes(for: selectedMetricIDs)
        let readTypes = HealthKitCatalog.objectTypes(for: hkCodes, includeGPX: includeGPX)
        guard !readTypes.isEmpty else { return .unnecessary }
        return try await healthStore.statusForAuthorizationRequest(toShare: [], read: readTypes)
    }

    func requestAuthorization(for selectedMetricIDs: Set<String>, includeGPX: Bool) async throws {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw HealthKitExportError.healthDataUnavailable
        }
        let hkCodes = MetricCatalog.hkCodes(for: selectedMetricIDs)
        let readTypes = HealthKitCatalog.objectTypes(for: hkCodes, includeGPX: includeGPX)
        guard !readTypes.isEmpty else { return }
        try await healthStore.requestAuthorization(toShare: [], read: readTypes)
    }

    func findEarliestSampleDate() async -> Date? {
        guard HKHealthStore.isHealthDataAvailable() else { return nil }
        var sampleTypes: [SampleTypeBox] = []
        if let step = HKQuantityType.quantityType(forIdentifier: .stepCount) {
            sampleTypes.append(SampleTypeBox(type: step))
        }
        if let hr = HKQuantityType.quantityType(forIdentifier: .heartRate) {
            sampleTypes.append(SampleTypeBox(type: hr))
        }
        if let energy = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned) {
            sampleTypes.append(SampleTypeBox(type: energy))
        }
        if let sleep = HKCategoryType.categoryType(forIdentifier: .sleepAnalysis) {
            sampleTypes.append(SampleTypeBox(type: sleep))
        }
        sampleTypes.append(SampleTypeBox(type: HKObjectType.workoutType()))

        return await withTaskGroup(of: Date?.self) { group in
            for boxedType in sampleTypes {
                group.addTask {
                    await self.queryEarliestStartDate(for: boxedType.type)
                }
            }
            var earliest: Date?
            for await found in group {
                guard let found else { continue }
                if let current = earliest {
                    if found < current { earliest = found }
                } else {
                    earliest = found
                }
            }
            return earliest
        }
    }

    func export(
        start: Date,
        end: Date,
        selectedMetricIDs: Set<String>,
        includeGPX: Bool,
        isIncremental: Bool = false,
        appVersion: String,
        progress: @escaping @Sendable (Int, Double) -> Void
    ) async throws -> ExportRunResult {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw HealthKitExportError.healthDataUnavailable
        }
        guard !selectedMetricIDs.isEmpty else {
            throw HealthKitExportError.emptySelection
        }

        let fm = FileManager.default
        let stageDir = fm.temporaryDirectory.appendingPathComponent("corbase-stage-\(UUID().uuidString)")
        try fm.createDirectory(at: stageDir, withIntermediateDirectories: true)
        try? fm.setAttributes(
            [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
            ofItemAtPath: stageDir.path
        )
        let activeMarkerURL = stageDir.appendingPathComponent(SyncFolderManager.activeStageMarkerFilename)
        touchActiveMarker(at: activeMarkerURL)
        defer { try? fm.removeItem(at: stageDir) }

        let samplesCSVURL = stageDir.appendingPathComponent("samples.csv")
        let sleepCSVURL = stageDir.appendingPathComponent("sleep.csv")

        let hkCodes = MetricCatalog.hkCodes(for: selectedMetricIDs)
        let deviceTZ = TimeZone.current
        let chunks = DateRangeValidator.dateChunks(from: start, to: end, chunkDays: 90)
        let isMultiChunk = chunks.count > 1

        var phase0Tasks: [SampleSpecTask] = []
        let quantityCodes = hkCodes
            .filter { $0.hasPrefix("HKQuantityTypeIdentifier") }
            .sorted()
        for code in quantityCodes {
            if let spec = HealthKitCatalog.quantityType(for: code) {
                phase0Tasks.append(.quantity(code, spec))
            }
        }
        let categoryCodes = hkCodes
            .filter { $0.hasPrefix("HKCategoryTypeIdentifier") && $0 != "HKCategoryTypeIdentifierSleepAnalysis" }
            .sorted()
        for code in categoryCodes {
            if let cType = HealthKitCatalog.categoryType(for: code) {
                phase0Tasks.append(.category(code, cType))
            }
        }

        // Phase 0: Quantity & non-sleep Category samples streamed to disk via bounded parallel pagination
        progress(0, 0.05)
        let samplesWriter = try BufferedFileWriter(url: samplesCSVURL)
        try samplesWriter.append(CSVWriter.samplesHeader)
        let effortCollector = EffortSampleCollector()
        var sampleCount = 0

        for (chunkIdx, chunk) in chunks.enumerated() {
            try Task.checkCancellation()
            touchActiveMarker(at: activeMarkerURL)
            let isLastChunk = chunkIdx == chunks.count - 1

            let chunkSamples = try await withThrowingTaskGroup(of: Int.self) { group in
                var iterator = phase0Tasks.makeIterator()
                var inFlight = 0
                var total = 0

                func enqueueNext() -> Bool {
                    guard let task = iterator.next() else { return false }
                    inFlight += 1
                    group.addTask {
                        try await self.exportSampleTask(
                            task,
                            chunk: chunk,
                            isMultiChunk: isMultiChunk,
                            isLastChunk: isLastChunk,
                            deviceTZ: deviceTZ,
                            activeMarkerURL: activeMarkerURL,
                            writer: samplesWriter,
                            effortCollector: effortCollector
                        )
                    }
                    return true
                }

                while inFlight < Self.maxPhase0Concurrency && enqueueNext() {}

                while let written = try await group.next() {
                    total += written
                    inFlight -= 1
                    _ = enqueueNext()
                }
                return total
            }

            sampleCount += chunkSamples
            let frac = Double(chunkIdx + 1) / Double(max(1, chunks.count))
            progress(0, 0.05 + 0.55 * frac)
        }
        try samplesWriter.finish()

        // Phase 1: Sleep segments streamed to disk in paginated chunks
        progress(1, 0.60)
        let sleepWriter = try BufferedFileWriter(url: sleepCSVURL)
        try sleepWriter.append(CSVWriter.sleepHeader)
        var sleepCount = 0
        var sleepMetaCache = SampleMetadataCache(deviceTZ: deviceTZ)

        if hkCodes.contains("HKCategoryTypeIdentifierSleepAnalysis"),
           let sleepType = HKCategoryType.categoryType(forIdentifier: .sleepAnalysis) {
            let sleepStart = DateRangeValidator.sleepWindowStart(
                exportStart: start,
                exportEnd: end,
                isIncremental: isIncremental
            )
            let sleepChunks = DateRangeValidator.dateChunks(from: sleepStart, to: end, chunkDays: 90)
            let isSleepMultiChunk = sleepChunks.count > 1
            for (chunkIdx, chunk) in sleepChunks.enumerated() {
                try Task.checkCancellation()
                touchActiveMarker(at: activeMarkerURL)
                let isLastChunk = chunkIdx == sleepChunks.count - 1
                let predEnd = isSleepMultiChunk && isLastChunk ? chunk.end.addingTimeInterval(1) : chunk.end
                let predicate = HKQuery.predicateForSamples(
                    withStart: chunk.start,
                    end: predEnd,
                    options: isSleepMultiChunk ? .strictStartDate : []
                )
                try await forEachAnchoredPage(type: sleepType, predicate: predicate) { samples in
                    var block = ""
                    block.reserveCapacity(min(samples.count * 80, 128 * 1024))
                    for case let sample as HKCategorySample in samples {
                        guard let stage = HealthKitCatalog.sleepStage(from: sample.value) else { continue }
                        let tz = sleepMetaCache.timeZone(from: sample.metadata)
                        let startISO = ISO8601OffsetFormatter.string(from: sample.startDate, timeZone: tz)
                        let endISO = sample.endDate == sample.startDate
                            ? startISO
                            : ISO8601OffsetFormatter.string(from: sample.endDate, timeZone: tz)
                        let row = SleepRow(
                            startAt: startISO,
                            endAt: endISO,
                            stage: stage,
                            sourceName: sleepMetaCache.sourceName(for: sample.sourceRevision.source)
                        )
                        CSVWriter.appendSleepRow(row, to: &block)
                        sleepCount += 1
                        if block.utf8.count >= 64 * 1024 {
                            try sleepWriter.append(block)
                            block.removeAll(keepingCapacity: true)
                        }
                    }
                    if !block.isEmpty {
                        try sleepWriter.append(block)
                    }
                }
                let frac = Double(chunkIdx + 1) / Double(max(1, sleepChunks.count))
                progress(1, 0.60 + 0.12 * frac)
            }
        }
        try sleepWriter.finish()

        // Phase 2: Workouts + GPX routes (streamed to disk per workout) + Activity Rings
        progress(2, 0.72)
        var workoutRecords: [WorkoutExportRecord] = []
        var seenWorkoutIDs = Set<UUID>()
        var workoutMetaCache = SampleMetadataCache(deviceTZ: deviceTZ)
        let effortSamples = effortCollector.snapshot().sorted { $0.start < $1.start }
        let routesDir = stageDir.appendingPathComponent("routes")
        var didCreateRoutesDir = false
        var routeFileURLs: [String: URL] = [:]

        if hkCodes.contains("HKWorkoutTypeIdentifier") {
            let workoutType = HKObjectType.workoutType()
            for (chunkIdx, chunk) in chunks.enumerated() {
                try Task.checkCancellation()
                touchActiveMarker(at: activeMarkerURL)
                let isLastChunk = chunkIdx == chunks.count - 1
                let predEnd = isMultiChunk && isLastChunk ? chunk.end.addingTimeInterval(1) : chunk.end
                let predicate = HKQuery.predicateForSamples(
                    withStart: chunk.start,
                    end: predEnd,
                    options: isMultiChunk ? .strictStartDate : []
                )
                var anchor: HKQueryAnchor?
                var pageCount = 0
                while true {
                    try Task.checkCancellation()
                    let page = try await queryAnchoredPage(type: workoutType, predicate: predicate, anchor: anchor)
                    pageCount += 1
                    var workoutsToProcess: [WorkoutBox] = []
                    workoutsToProcess.reserveCapacity(page.samples.count)
                    for case let workout as HKWorkout in page.samples {
                        guard seenWorkoutIDs.insert(workout.uuid).inserted else { continue }
                        workoutsToProcess.append(WorkoutBox(workout: workout))
                    }
                    for boxed in workoutsToProcess {
                        try Task.checkCancellation()
                        let workout = boxed.workout
                        let uuid = workout.uuid.uuidString
                        let tz = workoutMetaCache.timeZone(from: workout.metadata)
                        var routeFile: String?
                        if includeGPX {
                            let pts = try await queryWorkoutRoutePoints(for: workout)
                            if !pts.isEmpty {
                                if !didCreateRoutesDir {
                                    try fm.createDirectory(at: routesDir, withIntermediateDirectories: true)
                                    try? fm.setAttributes(
                                        [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
                                        ofItemAtPath: routesDir.path
                                    )
                                    didCreateRoutesDir = true
                                }
                                let filename = "workout_\(uuid).gpx"
                                let relPath = "routes/\(filename)"
                                let gpxURL = routesDir.appendingPathComponent(filename)
                                try autoreleasepool {
                                    let writer = try BufferedFileWriter(url: gpxURL)
                                    try writer.append(GPXWriter.header(name: relPath))
                                    var block = ""
                                    block.reserveCapacity(64 * 1024)
                                    for pt in pts {
                                        GPXWriter.appendPoint(pt, timeZone: tz, to: &block)
                                        if block.utf8.count >= 64 * 1024 {
                                            try writer.append(block)
                                            block.removeAll(keepingCapacity: true)
                                        }
                                    }
                                    if !block.isEmpty {
                                        try writer.append(block)
                                    }
                                    try writer.append(GPXWriter.footer)
                                    try writer.finish()
                                }
                                routeFileURLs[relPath] = gpxURL
                                routeFile = relPath
                            }
                        }
                        workoutRecords.append(
                            buildWorkoutRecord(
                                workout: workout,
                                timeZone: tz,
                                sourceName: workoutMetaCache.sourceName(for: workout.sourceRevision.source),
                                routeFile: routeFile,
                                effortSamples: effortSamples
                            )
                        )
                    }
                    let anchorAdvanced = page.newAnchor != nil && page.newAnchor != anchor
                    if !AnchoredPagination.shouldContinue(
                        samplesCount: page.samples.count,
                        deletedCount: page.deletedCount,
                        anchorAdvanced: anchorAdvanced,
                        pagesFetched: pageCount
                    ) {
                        break
                    }
                    anchor = page.newAnchor
                }
                let frac = Double(chunkIdx + 1) / Double(max(1, chunks.count))
                progress(2, 0.72 + 0.12 * frac)
            }
        }

        var activityByDay: [String: ActivitySummaryRow] = [:]
        if hkCodes.contains("HKActivitySummary") {
            for chunk in chunks {
                try Task.checkCancellation()
                touchActiveMarker(at: activeMarkerURL)
                let rows = try await queryActivitySummaries(start: chunk.start, end: chunk.end, timeZone: deviceTZ)
                for row in rows {
                    activityByDay[row.day] = row
                }
            }
        }
        let activityRows = activityByDay.values.sorted { $0.day < $1.day }

        // Phase 3: Stream final ZIP archive from disk
        progress(3, 0.88)
        touchActiveMarker(at: activeMarkerURL)
        let counts = ExportCounts(
            samples: sampleCount,
            sleep: sleepCount,
            workouts: workoutRecords.count,
            activitySummaries: activityRows.count,
            routes: routeFileURLs.count
        )
        let streamed = StreamedExportFiles(
            appVersion: appVersion,
            exportedAt: Date(),
            rangeStart: start,
            rangeEnd: end,
            deviceTimeZone: deviceTZ,
            counts: counts,
            samplesCSVURL: sampleCount > 0 ? samplesCSVURL : nil,
            sleepCSVURL: sleepCount > 0 ? sleepCSVURL : nil,
            workouts: workoutRecords,
            activitySummaries: activityRows,
            routeFileURLs: routeFileURLs
        )
        let archive = try CorbaseArchiveBuilder.buildArchive(streamed: streamed)
        progress(3, 1.0)

        return ExportRunResult(
            archive: archive,
            rangeStart: start,
            rangeEnd: end
        )
    }

    private func exportSampleTask(
        _ task: SampleSpecTask,
        chunk: (start: Date, end: Date),
        isMultiChunk: Bool,
        isLastChunk: Bool,
        deviceTZ: TimeZone,
        activeMarkerURL: URL,
        writer: BufferedFileWriter,
        effortCollector: EffortSampleCollector
    ) async throws -> Int {
        var metaCache = SampleMetadataCache(deviceTZ: deviceTZ)
        var writtenCount = 0

        switch task {
        case let .quantity(code, spec):
            let isDense = Self.denseQuantityCodes.contains(code)
            let isManualEffort = code == "HKQuantityTypeIdentifierWorkoutEffortScore"
            let isEstimatedEffort = code == "HKQuantityTypeIdentifierEstimatedWorkoutEffortScore"
            let subChunks = isDense
                ? DateRangeValidator.dateChunks(from: chunk.start, to: chunk.end, chunkDays: 30)
                : [chunk]
            let useStrictStart = isMultiChunk || subChunks.count > 1

            for (subIdx, subChunk) in subChunks.enumerated() {
                try Task.checkCancellation()
                touchActiveMarker(at: activeMarkerURL)
                let isFinalSub = isLastChunk && subIdx == subChunks.count - 1
                let predEnd = (useStrictStart && isFinalSub)
                    ? subChunk.end.addingTimeInterval(1)
                    : subChunk.end
                let predicate = HKQuery.predicateForSamples(
                    withStart: subChunk.start,
                    end: predEnd,
                    options: useStrictStart ? .strictStartDate : []
                )
                try await forEachAnchoredPage(type: spec.type, predicate: predicate) { samples in
                    var block = ""
                    block.reserveCapacity(min(samples.count * 100, 128 * 1024))
                    for case let sample as HKQuantitySample in samples {
                        let tz = metaCache.timeZone(from: sample.metadata)
                        let startISO = ISO8601OffsetFormatter.string(from: sample.startDate, timeZone: tz)
                        let endISO = sample.endDate == sample.startDate
                            ? startISO
                            : ISO8601OffsetFormatter.string(from: sample.endDate, timeZone: tz)
                        var val = sample.quantity.doubleValue(for: spec.unit)
                        if spec.scaleToPercent {
                            val *= 100.0
                        }
                        if isManualEffort || isEstimatedEffort {
                            effortCollector.append(
                                WorkoutEffortSample(
                                    start: sample.startDate,
                                    end: sample.endDate,
                                    score: val,
                                    isManual: isManualEffort
                                )
                            )
                        }
                        let row = SampleRow(
                            metricCode: code,
                            startAt: startISO,
                            endAt: endISO,
                            valueNum: val,
                            valueText: "",
                            unit: spec.unitLabel,
                            sourceName: metaCache.sourceName(for: sample.sourceRevision.source),
                            device: metaCache.deviceName(for: sample.device)
                        )
                        CSVWriter.appendSampleRow(row, to: &block)
                        writtenCount += 1
                        if block.utf8.count >= 64 * 1024 {
                            try writer.append(block)
                            block.removeAll(keepingCapacity: true)
                        }
                    }
                    if !block.isEmpty {
                        try writer.append(block)
                    }
                }
            }

        case let .category(code, cType):
            let predEnd = isMultiChunk && isLastChunk ? chunk.end.addingTimeInterval(1) : chunk.end
            let predicate = HKQuery.predicateForSamples(
                withStart: chunk.start,
                end: predEnd,
                options: isMultiChunk ? .strictStartDate : []
            )
            try await forEachAnchoredPage(type: cType, predicate: predicate) { samples in
                var block = ""
                block.reserveCapacity(min(samples.count * 100, 128 * 1024))
                for case let sample as HKCategorySample in samples {
                    let tz = metaCache.timeZone(from: sample.metadata)
                    let startISO = ISO8601OffsetFormatter.string(from: sample.startDate, timeZone: tz)
                    let endISO = sample.endDate == sample.startDate
                        ? startISO
                        : ISO8601OffsetFormatter.string(from: sample.endDate, timeZone: tz)
                    let row: SampleRow
                    if code == "HKCategoryTypeIdentifierMindfulSession" {
                        let minutes = max(0, sample.endDate.timeIntervalSince(sample.startDate) / 60.0)
                        row = SampleRow(
                            metricCode: code,
                            startAt: startISO,
                            endAt: endISO,
                            valueNum: minutes,
                            valueText: "",
                            unit: "min",
                            sourceName: metaCache.sourceName(for: sample.sourceRevision.source),
                            device: metaCache.deviceName(for: sample.device)
                        )
                    } else {
                        row = SampleRow(
                            metricCode: code,
                            startAt: startISO,
                            endAt: endISO,
                            valueNum: nil,
                            valueText: HealthKitCatalog.categoryText(code: code, rawValue: sample.value),
                            unit: "",
                            sourceName: metaCache.sourceName(for: sample.sourceRevision.source),
                            device: metaCache.deviceName(for: sample.device)
                        )
                    }
                    CSVWriter.appendSampleRow(row, to: &block)
                    writtenCount += 1
                    if block.utf8.count >= 64 * 1024 {
                        try writer.append(block)
                        block.removeAll(keepingCapacity: true)
                    }
                }
                if !block.isEmpty {
                    try writer.append(block)
                }
            }
        }

        return writtenCount
    }

    private func buildWorkoutRecord(
        workout: HKWorkout,
        timeZone: TimeZone,
        sourceName: String,
        routeFile: String?,
        effortSamples: [WorkoutEffortSample]
    ) -> WorkoutExportRecord {
        let countMin = HKUnit.count().unitDivided(by: .minute())
        let allStats = workout.allStatistics
        var statsByID: [String: HKStatistics] = [:]
        statsByID.reserveCapacity(allStats.count)
        for (qType, stats) in allStats {
            statsByID[qType.identifier] = stats
        }

        let hrStats = statsByID[HKQuantityTypeIdentifier.heartRate.rawValue]
        let hrAvg = hrStats?.averageQuantity()?.doubleValue(for: countMin)
        let hrMax = hrStats?.maximumQuantity()?.doubleValue(for: countMin)

        let energyKcal = statsByID[HKQuantityTypeIdentifier.activeEnergyBurned.rawValue]?
            .sumQuantity()?.doubleValue(for: .kilocalorie())
            ?? workout.totalEnergyBurned?.doubleValue(for: .kilocalorie())

        let distanceKm = workout.totalDistance?.doubleValue(for: .meterUnit(with: .kilo))
            ?? statsByID[HKQuantityTypeIdentifier.distanceWalkingRunning.rawValue]?
                .sumQuantity()?.doubleValue(for: .meterUnit(with: .kilo))

        let powerAvg = statsByID[HKQuantityTypeIdentifier.runningPower.rawValue]?
            .averageQuantity()?.doubleValue(for: .watt())
            ?? statsByID[HKQuantityTypeIdentifier.cyclingPower.rawValue]?
                .averageQuantity()?.doubleValue(for: .watt())

        let cadenceAvg = statsByID[HKQuantityTypeIdentifier.cyclingCadence.rawValue]?
            .averageQuantity()?.doubleValue(for: countMin)

        let metadata = workout.metadata
        let indoor = (metadata?[HKMetadataKeyIndoorWorkout] as? NSNumber)?.boolValue
        let elevationM = (metadata?[HKMetadataKeyElevationAscended] as? HKQuantity)?.doubleValue(for: .meter())
        let weatherTempC = (metadata?[HKMetadataKeyWeatherTemperature] as? HKQuantity)?
            .doubleValue(for: .degreeCelsius())
        let weatherHumidityPct = (metadata?[HKMetadataKeyWeatherHumidity] as? HKQuantity)
            .flatMap { DateRangeValidator.normalizeHumidityPercent($0.doubleValue(for: .percent())) }

        var effortScore = DateRangeValidator.resolveWorkoutEffortScore(
            workoutStart: workout.startDate,
            workoutEnd: workout.endDate,
            sortedSamples: effortSamples
        )
        if effortScore == nil, #available(iOS 18.0, *) {
            effortScore = statsByID[HKQuantityTypeIdentifier.workoutEffortScore.rawValue]?
                .averageQuantity()?.doubleValue(for: .appleEffortScore())
                ?? statsByID[HKQuantityTypeIdentifier.estimatedWorkoutEffortScore.rawValue]?
                    .averageQuantity()?.doubleValue(for: .appleEffortScore())
        }

        let events = (workout.workoutEvents ?? []).map { event in
            WorkoutEventRecord(
                type: HealthKitCatalog.workoutEventTypeString(event.type),
                startAt: ISO8601OffsetFormatter.string(from: event.dateInterval.start, timeZone: timeZone),
                endAt: ISO8601OffsetFormatter.string(from: event.dateInterval.end, timeZone: timeZone)
            )
        }

        var extraStats: [String: [String: String]] = [:]
        for (qType, stats) in allStats {
            var entry: [String: String] = [:]
            if let spec = HealthKitCatalog.quantityType(for: qType.identifier) {
                if let avg = stats.averageQuantity()?.doubleValue(for: spec.unit) {
                    entry["average"] = CSVWriter.formatNumber(spec.scaleToPercent ? avg * 100 : avg)
                }
                if let minV = stats.minimumQuantity()?.doubleValue(for: spec.unit) {
                    entry["minimum"] = CSVWriter.formatNumber(spec.scaleToPercent ? minV * 100 : minV)
                }
                if let maxV = stats.maximumQuantity()?.doubleValue(for: spec.unit) {
                    entry["maximum"] = CSVWriter.formatNumber(spec.scaleToPercent ? maxV * 100 : maxV)
                }
                if let sum = stats.sumQuantity()?.doubleValue(for: spec.unit) {
                    entry["sum"] = CSVWriter.formatNumber(spec.scaleToPercent ? sum * 100 : sum)
                }
                entry["unit"] = spec.unitLabel
            }
            if !entry.isEmpty {
                extraStats[qType.identifier] = entry
            }
        }

        return WorkoutExportRecord(
            uuid: workout.uuid.uuidString,
            activityType: HealthKitCatalog.workoutActivityTypeString(workout.workoutActivityType),
            startAt: ISO8601OffsetFormatter.string(from: workout.startDate, timeZone: timeZone),
            endAt: ISO8601OffsetFormatter.string(from: workout.endDate, timeZone: timeZone),
            durationMin: workout.duration / 60.0,
            energyKcal: energyKcal,
            distanceKm: distanceKm,
            hrAvg: hrAvg,
            hrMax: hrMax,
            powerAvg: powerAvg,
            elevationM: elevationM,
            cadenceAvg: cadenceAvg,
            indoor: indoor,
            weatherTempC: weatherTempC,
            weatherHumidityPct: weatherHumidityPct,
            effortScore: effortScore,
            events: events,
            routeFile: routeFile,
            sourceName: sourceName,
            stats: extraStats.isEmpty ? nil : extraStats
        )
    }

    private func executeCancellable<T: Sendable>(
        _ makeQuery: @escaping (@escaping @Sendable (Result<T, Error>) -> Void) -> HKQuery
    ) async throws -> T {
        let queryHolder = QueryHolder()
        let boxHolder = ContinuationBoxHolder<T>()

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<T, Error>) in
                let box = OneShotContinuation(continuation)
                boxHolder.set(box)

                if Task.isCancelled {
                    box.resume(throwing: CancellationError())
                    return
                }

                let query = makeQuery { result in
                    switch result {
                    case let .success(value):
                        box.resume(returning: value)
                    case let .failure(error):
                        box.resume(throwing: error)
                    }
                }

                if queryHolder.setAndCheckCancelled(query) {
                    healthStore.stop(query)
                    box.resume(throwing: CancellationError())
                    return
                }

                healthStore.execute(query)
            }
        } onCancel: {
            if let query = queryHolder.cancelAndTake() {
                healthStore.stop(query)
            }
            boxHolder.take()?.resume(throwing: CancellationError())
        }
    }

    private func queryAnchoredPage(
        type: HKSampleType,
        predicate: NSPredicate,
        anchor: HKQueryAnchor?
    ) async throws -> AnchoredPageBox {
        try await executeCancellable { complete in
            HKAnchoredObjectQuery(
                type: type,
                predicate: predicate,
                anchor: anchor,
                limit: Self.pageLimit
            ) { _, samples, deletedObjects, newAnchor, error in
                if let error {
                    complete(.failure(Self.mapError(error)))
                    return
                }
                complete(
                    .success(
                        AnchoredPageBox(
                            samples: samples ?? [],
                            deletedCount: deletedObjects?.count ?? 0,
                            newAnchor: newAnchor
                        )
                    )
                )
            }
        }
    }

    private func forEachAnchoredPage(
        type: HKSampleType,
        predicate: NSPredicate,
        body: ([HKSample]) throws -> Void
    ) async throws {
        var anchor: HKQueryAnchor?
        var pageCount = 0
        while true {
            try Task.checkCancellation()
            let page = try await queryAnchoredPage(type: type, predicate: predicate, anchor: anchor)
            pageCount += 1
            if !page.samples.isEmpty {
                try autoreleasepool {
                    try body(page.samples)
                }
            }
            let anchorAdvanced = page.newAnchor != nil && page.newAnchor != anchor
            if !AnchoredPagination.shouldContinue(
                samplesCount: page.samples.count,
                deletedCount: page.deletedCount,
                anchorAdvanced: anchorAdvanced,
                pagesFetched: pageCount
            ) {
                break
            }
            anchor = page.newAnchor
        }
    }

    private func queryEarliestStartDate(for sampleType: HKSampleType) async -> Date? {
        do {
            return try await executeCancellable { complete in
                let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)
                return HKSampleQuery(
                    sampleType: sampleType,
                    predicate: nil,
                    limit: 1,
                    sortDescriptors: [sort]
                ) { _, samples, error in
                    if let error {
                        complete(.failure(Self.mapError(error)))
                        return
                    }
                    complete(.success(samples?.first?.startDate))
                }
            }
        } catch {
            return nil
        }
    }

    private func queryWorkoutRoutePoints(for workout: HKWorkout) async throws -> [GPXTrackPoint] {
        let routeBox: WorkoutRoutesBox = try await executeCancellable { complete in
            let pred = HKQuery.predicateForObjects(from: workout)
            return HKSampleQuery(
                sampleType: HKSeriesType.workoutRoute(),
                predicate: pred,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: nil
            ) { _, samples, error in
                if let error {
                    complete(.failure(Self.mapError(error)))
                    return
                }
                complete(.success(WorkoutRoutesBox(routes: (samples as? [HKWorkoutRoute]) ?? [])))
            }
        }

        let collector = RoutePointCollector()
        for route in routeBox.routes {
            try Task.checkCancellation()
            try await executeCancellable { (complete: @escaping @Sendable (Result<Void, Error>) -> Void) in
                HKWorkoutRouteQuery(route: route) { _, locations, done, error in
                    if let error {
                        complete(.failure(Self.mapError(error)))
                        return
                    }
                    if let locations {
                        collector.append(locations: locations)
                    }
                    if done {
                        complete(.success(()))
                    }
                }
            }
        }
        var points = collector.takeAll()
        if points.count > 1 {
            var needsSort = false
            for idx in 1..<points.count where points[idx].timestamp < points[idx - 1].timestamp {
                needsSort = true
                break
            }
            if needsSort {
                points.sort { $0.timestamp < $1.timestamp }
            }
        }
        return points
    }

    private func queryActivitySummaries(
        start: Date,
        end: Date,
        timeZone: TimeZone
    ) async throws -> [ActivitySummaryRow] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let fixedCalendar = calendar
        var startComps = fixedCalendar.dateComponents([.era, .year, .month, .day], from: start)
        startComps.calendar = fixedCalendar
        var endComps = fixedCalendar.dateComponents([.era, .year, .month, .day], from: end)
        endComps.calendar = fixedCalendar
        let predicate = HKQuery.predicate(forActivitySummariesBetweenStart: startComps, end: endComps)

        return try await executeCancellable { complete in
            HKActivitySummaryQuery(predicate: predicate) { _, summaries, error in
                if let error {
                    complete(.failure(Self.mapError(error)))
                    return
                }
                let rows = (summaries ?? []).compactMap { s -> ActivitySummaryRow? in
                    let comps = s.dateComponents(for: fixedCalendar)
                    guard let y = comps.year, let m = comps.month, let d = comps.day else { return nil }
                    let day = String(format: "%04d-%02d-%02d", y, m, d)
                    return ActivitySummaryRow(
                        day: day,
                        activeEnergy: s.activeEnergyBurned.doubleValue(for: .kilocalorie()),
                        activeGoal: s.activeEnergyBurnedGoal.doubleValue(for: .kilocalorie()),
                        exerciseMin: s.appleExerciseTime.doubleValue(for: .minute()),
                        exerciseGoal: s.appleExerciseTimeGoal.doubleValue(for: .minute()),
                        standHours: s.appleStandHours.doubleValue(for: .count()),
                        standGoal: s.appleStandHoursGoal.doubleValue(for: .count())
                    )
                }.sorted { $0.day < $1.day }
                complete(.success(rows))
            }
        }
    }

    private func touchActiveMarker(at url: URL) {
        let fm = FileManager.default
        if fm.fileExists(atPath: url.path) {
            try? fm.setAttributes([.modificationDate: Date()], ofItemAtPath: url.path)
        } else {
            fm.createFile(
                atPath: url.path,
                contents: nil,
                attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication]
            )
        }
    }

    private static func mapError(_ error: Error) -> Error {
        if let hkError = error as? HKError, hkError.code == .errorDatabaseInaccessible {
            return HealthKitExportError.deviceLocked
        }
        return error
    }
}

private enum SampleSpecTask: @unchecked Sendable {
    case quantity(String, QuantityTypeSpec)
    case category(String, HKCategoryType)
}

private struct SampleTypeBox: @unchecked Sendable {
    let type: HKSampleType
}

private struct AnchoredPageBox: @unchecked Sendable {
    let samples: [HKSample]
    let deletedCount: Int
    let newAnchor: HKQueryAnchor?
}

private struct WorkoutRoutesBox: @unchecked Sendable {
    let routes: [HKWorkoutRoute]
}

private struct WorkoutBox: @unchecked Sendable {
    let workout: HKWorkout
}

private struct SampleMetadataCache {
    let deviceTZ: TimeZone
    private var tzCache: [String: TimeZone] = [:]

    init(deviceTZ: TimeZone) {
        self.deviceTZ = deviceTZ
    }

    mutating func timeZone(from metadata: [String: Any]?) -> TimeZone {
        guard let tzName = metadata?[HKMetadataKeyTimeZone] as? String, !tzName.isEmpty else {
            return deviceTZ
        }
        if let cached = tzCache[tzName] {
            return cached
        }
        let resolved = ISO8601OffsetFormatter.resolveTimeZone(identifier: tzName, fallback: deviceTZ)
        tzCache[tzName] = resolved
        return resolved
    }

    func sourceName(for source: HKSource) -> String {
        source.name
    }

    func deviceName(for device: HKDevice?) -> String? {
        guard let device else { return nil }
        let resolved = device.name ?? device.model ?? ""
        return resolved.isEmpty ? nil : resolved
    }
}

private final class OneShotContinuation<T: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<T, Error>?

    init(_ continuation: CheckedContinuation<T, Error>) {
        self.continuation = continuation
    }

    func resume(returning value: T) {
        lock.lock()
        let cont = continuation
        continuation = nil
        lock.unlock()
        cont?.resume(returning: value)
    }

    func resume(throwing error: Error) {
        lock.lock()
        let cont = continuation
        continuation = nil
        lock.unlock()
        cont?.resume(throwing: error)
    }
}

private final class ContinuationBoxHolder<T: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var box: OneShotContinuation<T>?

    func set(_ box: OneShotContinuation<T>) {
        lock.lock()
        self.box = box
        lock.unlock()
    }

    func take() -> OneShotContinuation<T>? {
        lock.lock()
        defer { lock.unlock() }
        let current = box
        box = nil
        return current
    }
}

private final class QueryHolder: @unchecked Sendable {
    private let lock = NSLock()
    private var query: HKQuery?
    private var isCancelled = false

    func setAndCheckCancelled(_ query: HKQuery) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if isCancelled {
            return true
        }
        self.query = query
        return false
    }

    func cancelAndTake() -> HKQuery? {
        lock.lock()
        defer { lock.unlock() }
        isCancelled = true
        let current = query
        query = nil
        return current
    }
}

private final class EffortSampleCollector: @unchecked Sendable {
    private let lock = NSLock()
    private var samples: [WorkoutEffortSample] = []

    func append(_ sample: WorkoutEffortSample) {
        lock.lock()
        samples.append(sample)
        lock.unlock()
    }

    func snapshot() -> [WorkoutEffortSample] {
        lock.lock()
        defer { lock.unlock() }
        return samples
    }
}

private final class RoutePointCollector: @unchecked Sendable {
    private let lock = NSLock()
    private var points: [GPXTrackPoint] = []

    func append(locations: [CLLocation]) {
        guard !locations.isEmpty else { return }
        lock.lock()
        for loc in locations {
            points.append(
                GPXTrackPoint(
                    latitude: loc.coordinate.latitude,
                    longitude: loc.coordinate.longitude,
                    elevation: loc.verticalAccuracy >= 0 ? loc.altitude : nil,
                    timestamp: loc.timestamp
                )
            )
        }
        lock.unlock()
    }

    func takeAll() -> [GPXTrackPoint] {
        lock.lock()
        defer { lock.unlock() }
        let result = points
        points = []
        return result
    }
}

private final class BufferedFileWriter: @unchecked Sendable {
    private static let flushThreshold = 64 * 1024
    private let lock = NSLock()
    private let fileHandle: FileHandle
    private var buffer = Data()
    private var isClosed = false

    init(url: URL) throws {
        FileManager.default.createFile(
            atPath: url.path,
            contents: nil,
            attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication]
        )
        self.fileHandle = try FileHandle(forWritingTo: url)
        self.buffer.reserveCapacity(Self.flushThreshold)
    }

    deinit {
        if !isClosed {
            try? fileHandle.close()
        }
    }

    func append(_ string: String) throws {
        guard !string.isEmpty else { return }
        lock.lock()
        defer { lock.unlock() }
        if !buffer.isEmpty && buffer.count + string.utf8.count >= Self.flushThreshold {
            try flushLocked()
        }
        if buffer.isEmpty && string.utf8.count >= Self.flushThreshold {
            var copy = string
            try copy.withUTF8 { raw in
                guard let base = raw.baseAddress else { return }
                let data = Data(
                    bytesNoCopy: UnsafeMutableRawPointer(mutating: base),
                    count: raw.count,
                    deallocator: .none
                )
                try fileHandle.write(contentsOf: data)
            }
            return
        }
        buffer.append(contentsOf: string.utf8)
        if buffer.count >= Self.flushThreshold {
            try flushLocked()
        }
    }

    func finish() throws {
        lock.lock()
        defer { lock.unlock() }
        try flushLocked()
        if !isClosed {
            try fileHandle.close()
            isClosed = true
        }
    }

    private func flushLocked() throws {
        guard !buffer.isEmpty else { return }
        try fileHandle.write(contentsOf: buffer)
        buffer.removeAll(keepingCapacity: true)
    }
}
