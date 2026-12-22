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
    let daysCount: Int
}

final class HealthKitExporter: @unchecked Sendable {
    private let healthStore = HKHealthStore()

    var isHealthDataAvailable: Bool {
        HKHealthStore.isHealthDataAvailable()
    }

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

    func findEarliestSampleDate(selectedMetricIDs: Set<String>) async -> Date? {
        guard HKHealthStore.isHealthDataAvailable() else { return nil }
        var sampleTypes: [HKSampleType] = []
        if let step = HKQuantityType.quantityType(forIdentifier: .stepCount) { sampleTypes.append(step) }
        if let hr = HKQuantityType.quantityType(forIdentifier: .heartRate) { sampleTypes.append(hr) }
        if let energy = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned) { sampleTypes.append(energy) }
        if let sleep = HKCategoryType.categoryType(forIdentifier: .sleepAnalysis) { sampleTypes.append(sleep) }
        sampleTypes.append(HKObjectType.workoutType())

        var earliest: Date?
        for sType in sampleTypes {
            if let found = await queryEarliestStartDate(for: sType) {
                if let current = earliest {
                    if found < current { earliest = found }
                } else {
                    earliest = found
                }
            }
        }
        return earliest
    }

    func export(
        start: Date,
        end: Date,
        selectedMetricIDs: Set<String>,
        includeGPX: Bool,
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
        defer { try? fm.removeItem(at: stageDir) }

        let samplesCSVURL = stageDir.appendingPathComponent("samples.csv")
        let sleepCSVURL = stageDir.appendingPathComponent("sleep.csv")

        let hkCodes = MetricCatalog.hkCodes(for: selectedMetricIDs)
        let deviceTZ = TimeZone.current
        var tzCache: [String: TimeZone] = [:]
        let chunks = DateRangeValidator.dateChunks(from: start, to: end, chunkDays: 90)
        let isMultiChunk = chunks.count > 1

        let quantitySpecs: [(String, QuantityTypeSpec)] = hkCodes
            .filter { $0.hasPrefix("HKQuantityTypeIdentifier") }
            .sorted()
            .compactMap { code in
                HealthKitCatalog.quantityType(for: code).map { (code, $0) }
            }
        let categorySpecs: [(String, HKCategoryType)] = hkCodes
            .filter { $0.hasPrefix("HKCategoryTypeIdentifier") && $0 != "HKCategoryTypeIdentifierSleepAnalysis" }
            .sorted()
            .compactMap { code in
                HealthKitCatalog.categoryType(for: code).map { (code, $0) }
            }

        // Phase 0: Quantity & non-sleep Category samples streamed to disk in 90-day chunks
        progress(0, 0.05)
        let samplesWriter = try BufferedFileWriter(url: samplesCSVURL)
        try samplesWriter.append(CSVWriter.samplesHeader)
        var sampleCount = 0

        for (chunkIdx, chunk) in chunks.enumerated() {
            try Task.checkCancellation()
            let isLastChunk = chunkIdx == chunks.count - 1
            let predEnd = isMultiChunk && isLastChunk ? chunk.end.addingTimeInterval(1) : chunk.end
            let predicate = HKQuery.predicateForSamples(
                withStart: chunk.start,
                end: predEnd,
                options: isMultiChunk ? .strictStartDate : []
            )

            for (code, spec) in quantitySpecs {
                let fetched = try await queryQuantitySamples(spec: spec, predicate: predicate)
                try autoreleasepool {
                    var block = ""
                    block.reserveCapacity(min(fetched.count * 100, 128 * 1024))
                    for sample in fetched {
                        let tz = sampleTimeZone(from: sample.metadata, fallback: deviceTZ, cache: &tzCache)
                        let startISO = ISO8601OffsetFormatter.string(from: sample.startDate, timeZone: tz)
                        let endISO = sample.endDate == sample.startDate
                            ? startISO
                            : ISO8601OffsetFormatter.string(from: sample.endDate, timeZone: tz)
                        var val = sample.quantity.doubleValue(for: spec.unit)
                        if spec.scaleToPercent {
                            val *= 100.0
                        }
                        let row = SampleRow(
                            metricCode: code,
                            startAt: startISO,
                            endAt: endISO,
                            valueNum: val,
                            valueText: "",
                            unit: spec.unitLabel,
                            sourceName: sample.sourceRevision.source.name,
                            device: formatDevice(sample.device)
                        )
                        CSVWriter.appendSampleRow(row, to: &block)
                        sampleCount += 1
                        if block.utf8.count >= 64 * 1024 {
                            try samplesWriter.append(block)
                            block.removeAll(keepingCapacity: true)
                        }
                    }
                    if !block.isEmpty {
                        try samplesWriter.append(block)
                    }
                }
            }

            for (code, cType) in categorySpecs {
                let fetched = try await queryCategorySamples(type: cType, predicate: predicate)
                try autoreleasepool {
                    var block = ""
                    for sample in fetched {
                        let tz = sampleTimeZone(from: sample.metadata, fallback: deviceTZ, cache: &tzCache)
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
                                sourceName: sample.sourceRevision.source.name,
                                device: formatDevice(sample.device)
                            )
                        } else {
                            row = SampleRow(
                                metricCode: code,
                                startAt: startISO,
                                endAt: endISO,
                                valueNum: nil,
                                valueText: HealthKitCatalog.categoryText(code: code, rawValue: sample.value),
                                unit: "",
                                sourceName: sample.sourceRevision.source.name,
                                device: formatDevice(sample.device)
                            )
                        }
                        CSVWriter.appendSampleRow(row, to: &block)
                        sampleCount += 1
                        if block.utf8.count >= 64 * 1024 {
                            try samplesWriter.append(block)
                            block.removeAll(keepingCapacity: true)
                        }
                    }
                    if !block.isEmpty {
                        try samplesWriter.append(block)
                    }
                }
            }

            let frac = Double(chunkIdx + 1) / Double(max(1, chunks.count))
            progress(0, 0.05 + 0.55 * frac)
        }
        try samplesWriter.finish()

        // Phase 1: Sleep segments streamed to disk
        progress(1, 0.60)
        let sleepWriter = try BufferedFileWriter(url: sleepCSVURL)
        try sleepWriter.append(CSVWriter.sleepHeader)
        var sleepCount = 0

        if hkCodes.contains("HKCategoryTypeIdentifierSleepAnalysis"),
           let sleepType = HKCategoryType.categoryType(forIdentifier: .sleepAnalysis) {
            for (chunkIdx, chunk) in chunks.enumerated() {
                try Task.checkCancellation()
                let isLastChunk = chunkIdx == chunks.count - 1
                let predEnd = isMultiChunk && isLastChunk ? chunk.end.addingTimeInterval(1) : chunk.end
                let predicate = HKQuery.predicateForSamples(
                    withStart: chunk.start,
                    end: predEnd,
                    options: isMultiChunk ? .strictStartDate : []
                )
                let fetched = try await queryCategorySamples(type: sleepType, predicate: predicate)
                try autoreleasepool {
                    var block = ""
                    for sample in fetched {
                        guard let stage = HealthKitCatalog.sleepStage(from: sample.value) else { continue }
                        let tz = sampleTimeZone(from: sample.metadata, fallback: deviceTZ, cache: &tzCache)
                        let startISO = ISO8601OffsetFormatter.string(from: sample.startDate, timeZone: tz)
                        let endISO = sample.endDate == sample.startDate
                            ? startISO
                            : ISO8601OffsetFormatter.string(from: sample.endDate, timeZone: tz)
                        let row = SleepRow(
                            startAt: startISO,
                            endAt: endISO,
                            stage: stage,
                            sourceName: sample.sourceRevision.source.name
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
                let frac = Double(chunkIdx + 1) / Double(max(1, chunks.count))
                progress(1, 0.60 + 0.12 * frac)
            }
        }
        try sleepWriter.finish()

        // Phase 2: Workouts + GPX routes (streamed to disk per workout) + Activity Rings
        progress(2, 0.72)
        var workoutRecords: [WorkoutExportRecord] = []
        var seenWorkoutIDs = Set<String>()
        let routesDir = stageDir.appendingPathComponent("routes")
        var didCreateRoutesDir = false
        var routeFileURLs: [String: URL] = [:]

        if hkCodes.contains("HKWorkoutTypeIdentifier") {
            for (chunkIdx, chunk) in chunks.enumerated() {
                try Task.checkCancellation()
                let isLastChunk = chunkIdx == chunks.count - 1
                let predEnd = isMultiChunk && isLastChunk ? chunk.end.addingTimeInterval(1) : chunk.end
                let predicate = HKQuery.predicateForSamples(
                    withStart: chunk.start,
                    end: predEnd,
                    options: isMultiChunk ? .strictStartDate : []
                )
                let workouts = try await queryWorkouts(predicate: predicate)
                for workout in workouts {
                    let uuid = workout.uuid.uuidString
                    guard seenWorkoutIDs.insert(uuid).inserted else { continue }
                    let tz = sampleTimeZone(from: workout.metadata, fallback: deviceTZ, cache: &tzCache)
                    var routeFile: String?
                    if includeGPX {
                        let pts = try await queryWorkoutRoutePoints(for: workout)
                        if !pts.isEmpty {
                            if !didCreateRoutesDir {
                                try fm.createDirectory(at: routesDir, withIntermediateDirectories: true)
                                didCreateRoutesDir = true
                            }
                            let filename = "workout_\(uuid).gpx"
                            let relPath = "routes/\(filename)"
                            let gpxURL = routesDir.appendingPathComponent(filename)
                            try autoreleasepool {
                                let writer = try BufferedFileWriter(url: gpxURL)
                                try writer.append(GPXWriter.header(name: relPath))
                                for pt in pts {
                                    try writer.append(GPXWriter.formatPoint(pt, timeZone: tz))
                                }
                                try writer.append(GPXWriter.footer)
                                try writer.finish()
                            }
                            routeFileURLs[relPath] = gpxURL
                            routeFile = relPath
                        }
                    }
                    workoutRecords.append(
                        buildWorkoutRecord(workout: workout, timeZone: tz, routeFile: routeFile)
                    )
                }
                let frac = Double(chunkIdx + 1) / Double(max(1, chunks.count))
                progress(2, 0.72 + 0.12 * frac)
            }
        }

        var activityByDay: [String: ActivitySummaryRow] = [:]
        if hkCodes.contains("HKActivitySummary") {
            for chunk in chunks {
                let rows = try await queryActivitySummaries(start: chunk.start, end: chunk.end, timeZone: deviceTZ)
                for row in rows {
                    activityByDay[row.day] = row
                }
            }
        }
        let activityRows = activityByDay.values.sorted { $0.day < $1.day }

        // Phase 3: Stream final ZIP archive from disk
        progress(3, 0.88)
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
        let daysCount = DateRangeValidator.inclusiveDays(from: start, to: end)
        progress(3, 1.0)

        return ExportRunResult(
            archive: archive,
            rangeStart: start,
            rangeEnd: end,
            daysCount: daysCount
        )
    }

    private func buildWorkoutRecord(
        workout: HKWorkout,
        timeZone: TimeZone,
        routeFile: String?
    ) -> WorkoutExportRecord {
        let countMin = HKUnit.count().unitDivided(by: .minute())
        let hrStats = HKQuantityType.quantityType(forIdentifier: .heartRate).flatMap {
            workout.statistics(for: $0)
        }
        let hrAvg = hrStats?.averageQuantity()?.doubleValue(for: countMin)
        let hrMax = hrStats?.maximumQuantity()?.doubleValue(for: countMin)

        let energyKcal = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned)
            .flatMap { workout.statistics(for: $0)?.sumQuantity()?.doubleValue(for: .kilocalorie()) }
            ?? workout.totalEnergyBurned?.doubleValue(for: .kilocalorie())

        let distanceKm = workout.totalDistance?.doubleValue(for: .meterUnit(with: .kilo))
            ?? HKQuantityType.quantityType(forIdentifier: .distanceWalkingRunning)
                .flatMap { workout.statistics(for: $0)?.sumQuantity()?.doubleValue(for: .meterUnit(with: .kilo)) }

        let powerAvg = HKQuantityType.quantityType(forIdentifier: .runningPower)
            .flatMap { workout.statistics(for: $0)?.averageQuantity()?.doubleValue(for: .watt()) }
            ?? HKQuantityType.quantityType(forIdentifier: .cyclingPower)
                .flatMap { workout.statistics(for: $0)?.averageQuantity()?.doubleValue(for: .watt()) }

        let cadenceAvg = HKQuantityType.quantityType(forIdentifier: .cyclingCadence)
            .flatMap { workout.statistics(for: $0)?.averageQuantity()?.doubleValue(for: countMin) }

        let metadata = workout.metadata
        let indoor = (metadata?[HKMetadataKeyIndoorWorkout] as? NSNumber)?.boolValue
        let elevationM = (metadata?[HKMetadataKeyElevationAscended] as? HKQuantity)?.doubleValue(for: .meter())
        let weatherTempC = (metadata?[HKMetadataKeyWeatherTemperature] as? HKQuantity)?
            .doubleValue(for: .degreeCelsius())
        let weatherHumidityPct = (metadata?[HKMetadataKeyWeatherHumidity] as? HKQuantity)
            .map { $0.doubleValue(for: .percent()) * 100.0 }

        var effortScore: Double?
        if #available(iOS 18.0, *) {
            effortScore = HKQuantityType.quantityType(forIdentifier: .workoutEffortScore)
                .flatMap { workout.statistics(for: $0)?.averageQuantity()?.doubleValue(for: .appleEffortScore()) }
        }

        let events = (workout.workoutEvents ?? []).map { event in
            WorkoutEventRecord(
                type: HealthKitCatalog.workoutEventTypeString(event.type),
                startAt: ISO8601OffsetFormatter.string(from: event.dateInterval.start, timeZone: timeZone),
                endAt: ISO8601OffsetFormatter.string(from: event.dateInterval.end, timeZone: timeZone)
            )
        }

        var extraStats: [String: [String: String]] = [:]
        for (qType, stats) in workout.allStatistics {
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
            sourceName: workout.sourceRevision.source.name,
            stats: extraStats.isEmpty ? nil : extraStats
        )
    }

    private func queryEarliestStartDate(for sampleType: HKSampleType) async -> Date? {
        await withCheckedContinuation { continuation in
            let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)
            let query = HKSampleQuery(
                sampleType: sampleType,
                predicate: nil,
                limit: 1,
                sortDescriptors: [sort]
            ) { _, samples, _ in
                continuation.resume(returning: samples?.first?.startDate)
            }
            healthStore.execute(query)
        }
    }

    private func queryQuantitySamples(
        spec: QuantityTypeSpec,
        predicate: NSPredicate
    ) async throws -> [HKQuantitySample] {
        try await withCheckedThrowingContinuation { continuation in
            let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)
            let query = HKSampleQuery(
                sampleType: spec.type,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [sort]
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: Self.mapError(error))
                    return
                }
                continuation.resume(returning: (samples as? [HKQuantitySample]) ?? [])
            }
            healthStore.execute(query)
        }
    }

    private func queryCategorySamples(
        type: HKCategoryType,
        predicate: NSPredicate
    ) async throws -> [HKCategorySample] {
        try await withCheckedThrowingContinuation { continuation in
            let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)
            let query = HKSampleQuery(
                sampleType: type,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [sort]
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: Self.mapError(error))
                    return
                }
                continuation.resume(returning: (samples as? [HKCategorySample]) ?? [])
            }
            healthStore.execute(query)
        }
    }

    private func queryWorkouts(predicate: NSPredicate) async throws -> [HKWorkout] {
        try await withCheckedThrowingContinuation { continuation in
            let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)
            let query = HKSampleQuery(
                sampleType: HKObjectType.workoutType(),
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [sort]
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: Self.mapError(error))
                    return
                }
                continuation.resume(returning: (samples as? [HKWorkout]) ?? [])
            }
            healthStore.execute(query)
        }
    }

    private func queryWorkoutRoutePoints(for workout: HKWorkout) async throws -> [GPXTrackPoint] {
        let routeObjects: [HKWorkoutRoute] = try await withCheckedThrowingContinuation { continuation in
            let pred = HKQuery.predicateForObjects(from: workout)
            let query = HKSampleQuery(
                sampleType: HKSeriesType.workoutRoute(),
                predicate: pred,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: nil
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: Self.mapError(error))
                    return
                }
                continuation.resume(returning: (samples as? [HKWorkoutRoute]) ?? [])
            }
            healthStore.execute(query)
        }

        var points: [GPXTrackPoint] = []
        for route in routeObjects {
            let chunk: [GPXTrackPoint] = try await withCheckedThrowingContinuation { continuation in
                let collector = RoutePointCollector()
                let query = HKWorkoutRouteQuery(route: route) { _, locations, done, error in
                    if let error {
                        continuation.resume(throwing: Self.mapError(error))
                        return
                    }
                    if let locations {
                        let mapped = locations.map { loc in
                            GPXTrackPoint(
                                latitude: loc.coordinate.latitude,
                                longitude: loc.coordinate.longitude,
                                elevation: loc.verticalAccuracy >= 0 ? loc.altitude : nil,
                                timestamp: loc.timestamp
                            )
                        }
                        collector.append(mapped)
                    }
                    if done {
                        continuation.resume(returning: collector.snapshot())
                    }
                }
                healthStore.execute(query)
            }
            points.append(contentsOf: chunk)
        }
        return points.sorted { $0.timestamp < $1.timestamp }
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

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKActivitySummaryQuery(predicate: predicate) { _, summaries, error in
                if let error {
                    continuation.resume(throwing: Self.mapError(error))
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
                continuation.resume(returning: rows)
            }
            healthStore.execute(query)
        }
    }

    private func sampleTimeZone(
        from metadata: [String: Any]?,
        fallback: TimeZone,
        cache: inout [String: TimeZone]
    ) -> TimeZone {
        guard let tzName = metadata?[HKMetadataKeyTimeZone] as? String, !tzName.isEmpty else {
            return fallback
        }
        if let cached = cache[tzName] {
            return cached
        }
        let resolved = ISO8601OffsetFormatter.resolveTimeZone(identifier: tzName, fallback: fallback)
        cache[tzName] = resolved
        return resolved
    }

    private func formatDevice(_ device: HKDevice?) -> String? {
        guard let device else { return nil }
        return device.name ?? device.model
    }

    private static func mapError(_ error: Error) -> Error {
        if let hkError = error as? HKError, hkError.code == .errorDatabaseInaccessible {
            return HealthKitExportError.deviceLocked
        }
        return error
    }
}

private final class RoutePointCollector: @unchecked Sendable {
    private let lock = NSLock()
    private var points: [GPXTrackPoint] = []

    func append(_ newPoints: [GPXTrackPoint]) {
        lock.lock()
        points.append(contentsOf: newPoints)
        lock.unlock()
    }

    func snapshot() -> [GPXTrackPoint] {
        lock.lock()
        defer { lock.unlock() }
        return points
    }
}

private final class BufferedFileWriter {
    private static let flushThreshold = 64 * 1024
    private let fileHandle: FileHandle
    private var buffer = Data()
    private var isClosed = false

    init(url: URL) throws {
        FileManager.default.createFile(atPath: url.path, contents: nil)
        self.fileHandle = try FileHandle(forWritingTo: url)
        self.buffer.reserveCapacity(Self.flushThreshold)
    }

    deinit {
        if !isClosed {
            try? fileHandle.close()
        }
    }

    func append(_ string: String) throws {
        buffer.append(contentsOf: string.utf8)
        if buffer.count >= Self.flushThreshold {
            try flush()
        }
    }

    func flush() throws {
        guard !buffer.isEmpty else { return }
        try fileHandle.write(contentsOf: buffer)
        buffer.removeAll(keepingCapacity: true)
    }

    func finish() throws {
        try flush()
        if !isClosed {
            try fileHandle.close()
            isClosed = true
        }
    }
}
