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

    func requestAuthorization(for selectedMetricIDs: Set<String>, includeGPX: Bool) async throws {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw HealthKitExportError.healthDataUnavailable
        }
        let hkCodes = MetricCatalog.hkCodes(for: selectedMetricIDs)
        let readTypes = HealthKitCatalog.objectTypes(for: hkCodes, includeGPX: includeGPX)
        guard !readTypes.isEmpty else { return }
        try await healthStore.requestAuthorization(toShare: [], read: readTypes)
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

        let hkCodes = MetricCatalog.hkCodes(for: selectedMetricIDs)
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: [])
        let deviceTZ = TimeZone.current

        // Phase 0: Quantity & non-sleep Category samples
        progress(0, 0.1)
        var samples: [SampleRow] = []
        let quantityCodes = hkCodes.filter { $0.hasPrefix("HKQuantityTypeIdentifier") }.sorted()
        for code in quantityCodes {
            guard let spec = HealthKitCatalog.quantityType(for: code) else { continue }
            let fetched = try await queryQuantitySamples(spec: spec, predicate: predicate)
            samples.reserveCapacity(samples.count + fetched.count)
            for sample in fetched {
                let tz = sampleTimeZone(from: sample.metadata, fallback: deviceTZ)
                var val = sample.quantity.doubleValue(for: spec.unit)
                if spec.scaleToPercent {
                    val *= 100.0
                }
                samples.append(
                    SampleRow(
                        metricCode: code,
                        startAt: ISO8601OffsetFormatter.string(from: sample.startDate, timeZone: tz),
                        endAt: ISO8601OffsetFormatter.string(from: sample.endDate, timeZone: tz),
                        valueNum: val,
                        valueText: "",
                        unit: spec.unitLabel,
                        sourceName: sample.sourceRevision.source.name,
                        device: formatDevice(sample.device)
                    )
                )
            }
        }

        let categoryCodes = hkCodes.filter {
            $0.hasPrefix("HKCategoryTypeIdentifier") && $0 != "HKCategoryTypeIdentifierSleepAnalysis"
        }.sorted()
        for code in categoryCodes {
            guard let cType = HealthKitCatalog.categoryType(for: code) else { continue }
            let fetched = try await queryCategorySamples(type: cType, predicate: predicate)
            for sample in fetched {
                let tz = sampleTimeZone(from: sample.metadata, fallback: deviceTZ)
                let startISO = ISO8601OffsetFormatter.string(from: sample.startDate, timeZone: tz)
                let endISO = ISO8601OffsetFormatter.string(from: sample.endDate, timeZone: tz)
                if code == "HKCategoryTypeIdentifierMindfulSession" {
                    let minutes = max(0, sample.endDate.timeIntervalSince(sample.startDate) / 60.0)
                    samples.append(
                        SampleRow(
                            metricCode: code,
                            startAt: startISO,
                            endAt: endISO,
                            valueNum: minutes,
                            valueText: "",
                            unit: "min",
                            sourceName: sample.sourceRevision.source.name,
                            device: formatDevice(sample.device)
                        )
                    )
                } else {
                    samples.append(
                        SampleRow(
                            metricCode: code,
                            startAt: startISO,
                            endAt: endISO,
                            valueNum: nil,
                            valueText: HealthKitCatalog.categoryText(code: code, rawValue: sample.value),
                            unit: "",
                            sourceName: sample.sourceRevision.source.name,
                            device: formatDevice(sample.device)
                        )
                    )
                }
            }
        }

        // Phase 1: Sleep segments
        progress(1, 0.35)
        var sleepRows: [SleepRow] = []
        if hkCodes.contains("HKCategoryTypeIdentifierSleepAnalysis"),
           let sleepType = HKCategoryType.categoryType(forIdentifier: .sleepAnalysis) {
            let fetched = try await queryCategorySamples(type: sleepType, predicate: predicate)
            sleepRows.reserveCapacity(fetched.count)
            for sample in fetched {
                guard let stage = HealthKitCatalog.sleepStage(from: sample.value) else { continue }
                let tz = sampleTimeZone(from: sample.metadata, fallback: deviceTZ)
                sleepRows.append(
                    SleepRow(
                        startAt: ISO8601OffsetFormatter.string(from: sample.startDate, timeZone: tz),
                        endAt: ISO8601OffsetFormatter.string(from: sample.endDate, timeZone: tz),
                        stage: stage,
                        sourceName: sample.sourceRevision.source.name
                    )
                )
            }
        }

        // Phase 2: Workouts + GPX routes + Activity Rings
        progress(2, 0.65)
        var workoutRecords: [WorkoutExportRecord] = []
        var routes: [String: [GPXTrackPoint]] = [:]
        if hkCodes.contains("HKWorkoutTypeIdentifier") {
            let workouts = try await queryWorkouts(predicate: predicate)
            for workout in workouts {
                let tz = sampleTimeZone(from: workout.metadata, fallback: deviceTZ)
                let uuid = workout.uuid.uuidString
                var routeFile: String?
                if includeGPX {
                    let pts = try await queryWorkoutRoutePoints(for: workout)
                    if !pts.isEmpty {
                        let relPath = "routes/workout_\(uuid).gpx"
                        routes[relPath] = pts
                        routeFile = relPath
                    }
                }
                workoutRecords.append(
                    buildWorkoutRecord(workout: workout, timeZone: tz, routeFile: routeFile)
                )
            }
        }

        var activityRows: [ActivitySummaryRow] = []
        if hkCodes.contains("HKActivitySummary") {
            activityRows = try await queryActivitySummaries(start: start, end: end, timeZone: deviceTZ)
        }

        // Phase 3: Build ZIP archive
        progress(3, 0.88)
        let payload = ExportPayload(
            appVersion: appVersion,
            exportedAt: Date(),
            rangeStart: start,
            rangeEnd: end,
            deviceTimeZone: deviceTZ,
            samples: samples,
            sleep: sleepRows,
            workouts: workoutRecords,
            activitySummaries: activityRows,
            routes: routes
        )
        let archive = try CorbaseArchiveBuilder.buildArchive(payload: payload)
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

    private func sampleTimeZone(from metadata: [String: Any]?, fallback: TimeZone) -> TimeZone {
        let tzName = metadata?[HKMetadataKeyTimeZone] as? String
        return ISO8601OffsetFormatter.resolveTimeZone(identifier: tzName)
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
