import Foundation

public enum ExportPeriod: String, CaseIterable, Codable, Identifiable, Sendable {
    case sinceLast = "since_last"
    case sevenDays = "7d"
    case thirtyDays = "30d"
    case ninetyDays = "90d"
    case allTime = "all"
    case custom = "custom"

    public var id: String { rawValue }
}

public enum AutoExportMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case enabled
    case disabled

    public var id: String { rawValue }
}

public enum DisplayMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case auto
    case dark
    case light

    public var id: String { rawValue }
}

public enum LanguagePreference: String, CaseIterable, Codable, Identifiable, Sendable {
    case system
    case en
    case ru

    public var id: String { rawValue }
}

public enum AccentTheme: String, CaseIterable, Codable, Identifiable, Sendable {
    case orange
    case coral
    case cobalt
    case emerald
    case graphite

    public var id: String { rawValue }

    public var alternateIconName: String? {
        switch self {
        case .orange: return nil
        case .coral: return "AppIconCoral"
        case .cobalt: return "AppIconCobalt"
        case .emerald: return "AppIconEmerald"
        case .graphite: return "AppIconGraphite"
        }
    }

    public var brandIconAssetName: String {
        switch self {
        case .orange: return "BrandIcon"
        case .coral: return "BrandIconCoral"
        case .cobalt: return "BrandIconCobalt"
        case .emerald: return "BrandIconEmerald"
        case .graphite: return "BrandIconGraphite"
        }
    }
}

public enum AnchoredPagination {
    public static let maxPagesPerQuery = 10_000

    public static func shouldContinue(
        samplesCount: Int,
        deletedCount: Int,
        anchorAdvanced: Bool,
        pagesFetched: Int
    ) -> Bool {
        anchorAdvanced && (samplesCount + deletedCount > 0) && pagesFetched < maxPagesPerQuery
    }
}

public enum ExportPhase: Equatable, Sendable {
    case idle
    case running(stepIndex: Int, progress: Double)
    case done(samples: Int, workouts: Int, sizeBytes: Int, destination: String, fileURL: URL?)
    case fresh
    case failed(String)
}

public struct ExportCounts: Codable, Equatable, Sendable {
    public let samples: Int
    public let sleep: Int
    public let workouts: Int
    public let activitySummaries: Int
    public let routes: Int

    public init(
        samples: Int,
        sleep: Int,
        workouts: Int,
        activitySummaries: Int,
        routes: Int
    ) {
        self.samples = samples
        self.sleep = sleep
        self.workouts = workouts
        self.activitySummaries = activitySummaries
        self.routes = routes
    }

    private enum CodingKeys: String, CodingKey {
        case samples
        case sleep
        case workouts
        case activitySummaries = "activity_summaries"
        case routes
    }
}

public struct ExportManifest: Codable, Equatable, Sendable {
    public let schemaVersion: Int
    public let format: String
    public let appVersion: String
    public let exportedAt: String
    public let rangeStart: String
    public let rangeEnd: String
    public let deviceTZ: String
    public let counts: ExportCounts

    public init(
        schemaVersion: Int = 1,
        format: String = "corbase-ios",
        appVersion: String,
        exportedAt: String,
        rangeStart: String,
        rangeEnd: String,
        deviceTZ: String,
        counts: ExportCounts
    ) {
        self.schemaVersion = schemaVersion
        self.format = format
        self.appVersion = appVersion
        self.exportedAt = exportedAt
        self.rangeStart = rangeStart
        self.rangeEnd = rangeEnd
        self.deviceTZ = deviceTZ
        self.counts = counts
    }

    private enum CodingKeys: String, CodingKey {
        case schemaVersion = "schema_version"
        case format
        case appVersion = "app_version"
        case exportedAt = "exported_at"
        case rangeStart = "range_start"
        case rangeEnd = "range_end"
        case deviceTZ = "device_tz"
        case counts
    }
}

public struct SampleRow: Equatable, Sendable {
    public let metricCode: String
    public let startAt: String
    public let endAt: String
    public let valueNum: Double?
    public let valueText: String
    public let unit: String
    public let sourceName: String
    public let device: String?

    public init(
        metricCode: String,
        startAt: String,
        endAt: String,
        valueNum: Double?,
        valueText: String,
        unit: String,
        sourceName: String,
        device: String?
    ) {
        self.metricCode = metricCode
        self.startAt = startAt
        self.endAt = endAt
        self.valueNum = valueNum
        self.valueText = valueText
        self.unit = unit
        self.sourceName = sourceName
        self.device = device
    }
}

public enum SleepStage: String, Codable, CaseIterable, Sendable {
    case deep = "Deep"
    case core = "Core"
    case rem = "REM"
    case awake = "Awake"
    case inBed = "InBed"
    case sleep = "Sleep"
}

public struct SleepRow: Equatable, Sendable {
    public let startAt: String
    public let endAt: String
    public let stage: SleepStage
    public let sourceName: String

    public init(startAt: String, endAt: String, stage: SleepStage, sourceName: String) {
        self.startAt = startAt
        self.endAt = endAt
        self.stage = stage
        self.sourceName = sourceName
    }
}

public struct WorkoutEventRecord: Codable, Equatable, Sendable {
    public let type: String
    public let startAt: String
    public let endAt: String

    public init(type: String, startAt: String, endAt: String) {
        self.type = type
        self.startAt = startAt
        self.endAt = endAt
    }

    private enum CodingKeys: String, CodingKey {
        case type
        case startAt = "start_at"
        case endAt = "end_at"
    }
}

public struct WorkoutExportRecord: Codable, Equatable, Sendable {
    public let uuid: String
    public let activityType: String
    public let startAt: String
    public let endAt: String
    public let durationMin: Double
    public let energyKcal: Double?
    public let distanceKm: Double?
    public let hrAvg: Double?
    public let hrMax: Double?
    public let powerAvg: Double?
    public let elevationM: Double?
    public let cadenceAvg: Double?
    public let indoor: Bool?
    public let weatherTempC: Double?
    public let weatherHumidityPct: Double?
    public let effortScore: Double?
    public let events: [WorkoutEventRecord]
    public let routeFile: String?
    public let sourceName: String
    public let stats: [String: [String: String]]?

    public init(
        uuid: String,
        activityType: String,
        startAt: String,
        endAt: String,
        durationMin: Double,
        energyKcal: Double? = nil,
        distanceKm: Double? = nil,
        hrAvg: Double? = nil,
        hrMax: Double? = nil,
        powerAvg: Double? = nil,
        elevationM: Double? = nil,
        cadenceAvg: Double? = nil,
        indoor: Bool? = nil,
        weatherTempC: Double? = nil,
        weatherHumidityPct: Double? = nil,
        effortScore: Double? = nil,
        events: [WorkoutEventRecord] = [],
        routeFile: String? = nil,
        sourceName: String,
        stats: [String: [String: String]]? = nil
    ) {
        self.uuid = uuid
        self.activityType = activityType
        self.startAt = startAt
        self.endAt = endAt
        self.durationMin = durationMin
        self.energyKcal = energyKcal
        self.distanceKm = distanceKm
        self.hrAvg = hrAvg
        self.hrMax = hrMax
        self.powerAvg = powerAvg
        self.elevationM = elevationM
        self.cadenceAvg = cadenceAvg
        self.indoor = indoor
        self.weatherTempC = weatherTempC
        self.weatherHumidityPct = weatherHumidityPct
        self.effortScore = effortScore
        self.events = events
        self.routeFile = routeFile
        self.sourceName = sourceName
        self.stats = stats
    }

    private enum CodingKeys: String, CodingKey {
        case uuid
        case activityType = "activity_type"
        case startAt = "start_at"
        case endAt = "end_at"
        case durationMin = "duration_min"
        case energyKcal = "energy_kcal"
        case distanceKm = "distance_km"
        case hrAvg = "hr_avg"
        case hrMax = "hr_max"
        case powerAvg = "power_avg"
        case elevationM = "elevation_m"
        case cadenceAvg = "cadence_avg"
        case indoor
        case weatherTempC = "weather_temp_c"
        case weatherHumidityPct = "weather_humidity_pct"
        case effortScore = "effort_score"
        case events
        case routeFile = "route_file"
        case sourceName = "source_name"
        case stats
    }
}

public struct ActivitySummaryRow: Equatable, Sendable {
    public let day: String
    public let activeEnergy: Double?
    public let activeGoal: Double?
    public let exerciseMin: Double?
    public let exerciseGoal: Double?
    public let standHours: Double?
    public let standGoal: Double?

    public init(
        day: String,
        activeEnergy: Double?,
        activeGoal: Double?,
        exerciseMin: Double?,
        exerciseGoal: Double?,
        standHours: Double?,
        standGoal: Double?
    ) {
        self.day = day
        self.activeEnergy = activeEnergy
        self.activeGoal = activeGoal
        self.exerciseMin = exerciseMin
        self.exerciseGoal = exerciseGoal
        self.standHours = standHours
        self.standGoal = standGoal
    }
}

public struct GPXTrackPoint: Equatable, Sendable {
    public let latitude: Double
    public let longitude: Double
    public let elevation: Double?
    public let timestamp: Date

    public init(latitude: Double, longitude: Double, elevation: Double?, timestamp: Date) {
        self.latitude = latitude
        self.longitude = longitude
        self.elevation = elevation
        self.timestamp = timestamp
    }
}

public enum ExportHistoryStatus: String, Codable, Equatable, Sendable {
    case succeeded
    case failed
}

public struct ExportHistoryEntry: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public let exportedAt: Date
    public let rangeLabel: String
    public let period: ExportPeriod?
    public let status: ExportHistoryStatus?
    public let errorMessage: String?
    public let rangeStart: Date?
    public let rangeEnd: Date?
    public let sampleCount: Int
    public let workoutCount: Int
    public let sizeBytes: Int
    public let destination: String

    public var resolvedStatus: ExportHistoryStatus {
        status ?? .succeeded
    }

    public init(
        id: UUID = UUID(),
        exportedAt: Date,
        rangeLabel: String,
        period: ExportPeriod? = nil,
        status: ExportHistoryStatus? = .succeeded,
        errorMessage: String? = nil,
        rangeStart: Date? = nil,
        rangeEnd: Date? = nil,
        sampleCount: Int,
        workoutCount: Int,
        sizeBytes: Int,
        destination: String
    ) {
        self.id = id
        self.exportedAt = exportedAt
        self.rangeLabel = rangeLabel
        self.period = period
        self.status = status
        self.errorMessage = errorMessage
        self.rangeStart = rangeStart
        self.rangeEnd = rangeEnd
        self.sampleCount = sampleCount
        self.workoutCount = workoutCount
        self.sizeBytes = sizeBytes
        self.destination = destination
    }
}
