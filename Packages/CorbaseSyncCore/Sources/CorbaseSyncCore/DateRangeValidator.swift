import Foundation

public enum DateRangeValidationError: Error, Equatable, Sendable {
    case startAfterEnd
    case dateInFuture
}

public struct ResolvedExportWindow: Equatable, Sendable {
    public let start: Date
    public let end: Date
    public let daysCount: Int
    public let isOverlap: Bool
    public let isAllTime: Bool

    public init(start: Date, end: Date, daysCount: Int, isOverlap: Bool, isAllTime: Bool = false) {
        self.start = start
        self.end = end
        self.daysCount = daysCount
        self.isOverlap = isOverlap
        self.isAllTime = isAllTime
    }
}

public struct WorkoutEffortSample: Equatable, Sendable {
    public let start: Date
    public let end: Date
    public let score: Double
    public let isManual: Bool

    public init(start: Date, end: Date, score: Double, isManual: Bool) {
        self.start = start
        self.end = end
        self.score = score
        self.isManual = isManual
    }
}

public enum DateRangeValidator {
    public static let freshCooldownSeconds: TimeInterval = 15 * 60
    public static let incrementalOverlapSeconds: TimeInterval = 30 * 60
    public static let sleepIncrementalOverlapSeconds: TimeInterval = 24 * 60 * 60
    public static let maxIncrementalLookbackDays: Int = 90
    public static let autoGPXMaxDays: Int = 30
    public static let allTimeFallbackStart: Date = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return cal.date(from: DateComponents(year: 2014, month: 1, day: 1)) ?? Date(timeIntervalSince1970: 1_388_534_400)
    }()

    public static func validateCustomRange(
        startDay: Date,
        endDay: Date,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Result<ClosedRange<Date>, DateRangeValidationError> {
        let start = calendar.startOfDay(for: startDay)
        let endStart = calendar.startOfDay(for: endDay)
        let todayStart = calendar.startOfDay(for: now)

        if start > endStart {
            return .failure(.startAfterEnd)
        }
        if start > todayStart || endStart > todayStart {
            return .failure(.dateInFuture)
        }

        let endOfSelectedDay: Date
        if let nextDay = calendar.date(byAdding: .day, value: 1, to: endStart) {
            endOfSelectedDay = nextDay.addingTimeInterval(-1)
        } else {
            endOfSelectedDay = endStart
        }
        let clampedEnd = min(endOfSelectedDay, now)
        return .success(start...max(start, clampedEnd))
    }

    public static func resolveWindow(
        period: ExportPeriod,
        lastSuccessfulExportAt: Date?,
        customStart: Date,
        customEnd: Date,
        earliestHealthSampleDate: Date? = nil,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Result<ResolvedExportWindow, DateRangeValidationError> {
        switch period {
        case .sinceLast:
            if let last = lastSuccessfulExportAt {
                let overlapped = last.addingTimeInterval(-incrementalOverlapSeconds)
                let maxLookback = calendar.date(
                    byAdding: .day,
                    value: -maxIncrementalLookbackDays,
                    to: now
                ) ?? now.addingTimeInterval(-Double(maxIncrementalLookbackDays) * 86_400)
                let start = max(overlapped, maxLookback)
                let days = inclusiveDays(from: start, to: now, calendar: calendar)
                return .success(ResolvedExportWindow(start: start, end: now, daysCount: days, isOverlap: true))
            } else {
                let start = calendar.date(byAdding: .day, value: -6, to: calendar.startOfDay(for: now))
                    ?? now.addingTimeInterval(-7 * 86_400)
                return .success(ResolvedExportWindow(start: start, end: now, daysCount: 7, isOverlap: false))
            }

        case .sevenDays:
            let start = calendar.date(byAdding: .day, value: -6, to: calendar.startOfDay(for: now))
                ?? now.addingTimeInterval(-7 * 86_400)
            return .success(ResolvedExportWindow(start: start, end: now, daysCount: 7, isOverlap: false))

        case .thirtyDays:
            let start = calendar.date(byAdding: .day, value: -29, to: calendar.startOfDay(for: now))
                ?? now.addingTimeInterval(-30 * 86_400)
            return .success(ResolvedExportWindow(start: start, end: now, daysCount: 30, isOverlap: false))

        case .ninetyDays:
            let start = calendar.date(byAdding: .day, value: -89, to: calendar.startOfDay(for: now))
                ?? now.addingTimeInterval(-90 * 86_400)
            return .success(ResolvedExportWindow(start: start, end: now, daysCount: 90, isOverlap: false))

        case .allTime:
            let start = earliestHealthSampleDate.map { calendar.startOfDay(for: $0) } ?? allTimeFallbackStart
            let clampedStart = min(start, now)
            let days = inclusiveDays(from: clampedStart, to: now, calendar: calendar)
            return .success(ResolvedExportWindow(start: clampedStart, end: now, daysCount: days, isOverlap: false, isAllTime: true))

        case .custom:
            switch validateCustomRange(startDay: customStart, endDay: customEnd, now: now, calendar: calendar) {
            case let .success(range):
                let days = inclusiveDays(from: range.lowerBound, to: range.upperBound, calendar: calendar)
                return .success(
                    ResolvedExportWindow(start: range.lowerBound, end: range.upperBound, daysCount: days, isOverlap: false)
                )
            case let .failure(error):
                return .failure(error)
            }
        }
    }

    public static func dateChunks(
        from start: Date,
        to end: Date,
        chunkDays: Int = 90,
        calendar: Calendar = .current
    ) -> [(start: Date, end: Date)] {
        guard start < end, chunkDays > 0 else {
            return [(start: start, end: end)]
        }
        let totalDays = inclusiveDays(from: start, to: end, calendar: calendar)
        if totalDays <= chunkDays {
            return [(start: start, end: end)]
        }
        var chunks: [(start: Date, end: Date)] = []
        var cursor = start
        while cursor < end {
            let nextBoundary = calendar.date(byAdding: .day, value: chunkDays, to: cursor) ?? end
            let chunkEnd = min(nextBoundary, end)
            chunks.append((start: cursor, end: chunkEnd))
            if chunkEnd >= end {
                break
            }
            cursor = chunkEnd
        }
        return chunks
    }

    public static func inclusiveDays(from start: Date, to end: Date, calendar: Calendar = .current) -> Int {
        let s = calendar.startOfDay(for: start)
        let e = calendar.startOfDay(for: end)
        let diff = calendar.dateComponents([.day], from: s, to: e).day ?? 0
        return max(1, diff + 1)
    }

    public static func isFreshExport(lastSuccessfulExportAt: Date?, now: Date = Date()) -> Bool {
        guard let last = lastSuccessfulExportAt else { return false }
        let elapsed = now.timeIntervalSince(last)
        return elapsed >= 0 && elapsed < freshCooldownSeconds
    }

    public static func shouldAutoEnableGPX(daysCount: Int) -> Bool {
        daysCount > 0 && daysCount <= autoGPXMaxDays
    }

    public static func estimateArchiveSizeBytes(
        daysCount: Int,
        selectedCount: Int,
        totalCount: Int,
        includeGPX: Bool,
        hasWorkouts: Bool,
        hasSleep: Bool,
        hasRings: Bool,
        durationDays: Double? = nil
    ) -> Int {
        guard daysCount > 0, selectedCount > 0, totalCount > 0 else { return 0 }
        let effectiveDays = durationDays.map { max(0.02, $0) } ?? Double(daysCount)
        let ratio = Double(selectedCount) / Double(totalCount)
        let sampleCount = effectiveDays * 1920.0 * ratio
        let sleepCount = hasSleep ? effectiveDays * 28.0 : 0.0
        let workoutCount: Double
        if hasWorkouts {
            workoutCount = durationDays != nil
                ? (effectiveDays * 0.45)
                : max(daysCount >= 2 ? 1.0 : 0.0, (effectiveDays * 0.45).rounded())
        } else {
            workoutCount = 0.0
        }
        let gpxKB = (hasWorkouts && includeGPX) ? effectiveDays * 31.5 : 0.0
        let ringCount = hasRings ? max(durationDays != nil ? effectiveDays : Double(daysCount), 0.0) : 0.0

        let kb = max(
            4.0,
            2.0
                + sampleCount * 0.0084
                + sleepCount * 0.015
                + workoutCount * 1.6
                + gpxKB
                + ringCount * 0.08
        )
        return Int((kb * 1024.0).rounded())
    }

    public static func sleepWindowStart(
        exportStart: Date,
        exportEnd: Date,
        isIncremental: Bool,
        calendar: Calendar = .current
    ) -> Date {
        guard isIncremental else { return exportStart }
        let extraOverlap = max(0, sleepIncrementalOverlapSeconds - incrementalOverlapSeconds)
        let expanded = exportStart.addingTimeInterval(-extraOverlap)
        let maxLookback = calendar.date(
            byAdding: .day,
            value: -maxIncrementalLookbackDays,
            to: exportEnd
        ) ?? exportEnd.addingTimeInterval(-Double(maxIncrementalLookbackDays) * 86_400)
        return min(exportStart, max(expanded, maxLookback))
    }

    public static func formatWindowDuration(
        start: Date,
        end: Date,
        isRussian: Bool
    ) -> String {
        let totalSeconds = max(0, Int(end.timeIntervalSince(start).rounded()))
        let totalMinutes = totalSeconds / 60
        if totalMinutes < 1 {
            return isRussian ? "< 1м" : "< 1m"
        }
        if totalMinutes < 60 {
            return isRussian ? "\(totalMinutes)м" : "\(totalMinutes)m"
        }
        if totalMinutes < 24 * 60 {
            let hours = totalMinutes / 60
            let minutes = totalMinutes % 60
            if minutes == 0 {
                return isRussian ? "\(hours)ч" : "\(hours)h"
            }
            return isRussian ? "\(hours)ч \(minutes)м" : "\(hours)h \(minutes)m"
        }
        let days = max(1, Int((Double(totalSeconds) / 86_400.0).rounded()))
        return isRussian ? "\(days) дн." : "\(days) d"
    }

    public static func formatByteSize(_ bytes: Int) -> String {
        if bytes <= 0 {
            return "0 KB"
        }
        let kb = Double(bytes) / 1024.0
        if kb >= 1024.0 {
            return String(format: "%.1f MB", kb / 1024.0)
        }
        return "\(max(1, Int(kb.rounded()))) KB"
    }

    /// Normalizes HealthKit `HKMetadataKeyWeatherHumidity` `.percent()` output into `0...100`.
    /// Handles standard fractions (`0.74`), direct percentages (`74.0`), and hundredths (`7400.0`).
    /// Returns `nil` for non-finite or negative inputs.
    public static func normalizeHumidityPercent(_ raw: Double) -> Double? {
        guard raw.isFinite, raw >= 0.0 else { return nil }
        if raw > 100.0 {
            return min(100.0, raw / 100.0)
        }
        if raw > 1.0 {
            return raw
        }
        return raw * 100.0
    }

    /// Resolves a workout's effort score from Phase 0 `WorkoutEffortScore` / `EstimatedWorkoutEffortScore` samples.
    /// Prefers manual (`isManual == true`) scores over estimated ones, tie-breaking by largest overlap,
    /// latest `sample.end`, then smallest start delta.
    public static func resolveWorkoutEffortScore(
        workoutStart: Date,
        workoutEnd: Date,
        samples: [WorkoutEffortSample]
    ) -> Double? {
        guard !samples.isEmpty else { return nil }
        let sorted = samples.sorted { $0.start < $1.start }
        return resolveWorkoutEffortScore(
            workoutStart: workoutStart,
            workoutEnd: workoutEnd,
            sortedSamples: sorted
        )
    }

    /// Binary-search variant of `resolveWorkoutEffortScore` expecting `sortedSamples` sorted ascending by `start`.
    public static func resolveWorkoutEffortScore(
        workoutStart: Date,
        workoutEnd: Date,
        sortedSamples: [WorkoutEffortSample]
    ) -> Double? {
        guard !sortedSamples.isEmpty else { return nil }
        let workoutDur = max(0.0, workoutEnd.timeIntervalSince(workoutStart))
        let maxStart = workoutEnd.addingTimeInterval(5.0)
        let minEnd = workoutStart.addingTimeInterval(-5.0)

        var lo = 0
        var hi = sortedSamples.count
        while lo < hi {
            let mid = (lo + hi) / 2
            if sortedSamples[mid].start <= maxStart {
                lo = mid + 1
            } else {
                hi = mid
            }
        }
        let upperBound = lo
        guard upperBound > 0 else { return nil }

        typealias Candidate = (score: Double, overlap: TimeInterval, end: Date, startDelta: TimeInterval)
        var bestManual: Candidate?
        var bestEstimated: Candidate?

        func isBetter(_ candidate: Candidate, than current: Candidate) -> Bool {
            if candidate.overlap != current.overlap {
                return candidate.overlap > current.overlap
            }
            if candidate.end != current.end {
                return candidate.end > current.end
            }
            return candidate.startDelta < current.startDelta
        }

        for idx in 0..<upperBound {
            let sample = sortedSamples[idx]
            guard sample.score.isFinite, sample.end >= minEnd else { continue }

            let startDelta = abs(sample.start.timeIntervalSince(workoutStart))
            let endDelta = abs(sample.end.timeIntervalSince(workoutEnd))
            let exactMatch = startDelta <= 5.0 && endDelta <= 5.0

            let overlap = min(workoutEnd, sample.end).timeIntervalSince(max(workoutStart, sample.start))
            let sampleDur = max(0.0, sample.end.timeIntervalSince(sample.start))
            let maxDur = max(1.0, max(workoutDur, sampleDur))
            let overlapMatch = overlap > 0 && (overlap / maxDur) >= 0.5

            guard exactMatch || overlapMatch else { continue }
            let candidate: Candidate = (sample.score, max(0.0, overlap), sample.end, startDelta)

            if sample.isManual {
                if let current = bestManual {
                    if isBetter(candidate, than: current) {
                        bestManual = candidate
                    }
                } else {
                    bestManual = candidate
                }
            } else {
                if let current = bestEstimated {
                    if isBetter(candidate, than: current) {
                        bestEstimated = candidate
                    }
                } else {
                    bestEstimated = candidate
                }
            }
        }

        return bestManual?.score ?? bestEstimated?.score
    }
}
