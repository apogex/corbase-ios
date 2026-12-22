import Foundation

public enum MetricCategoryID: String, CaseIterable, Codable, Identifiable, Sendable {
    case heart
    case sleep
    case vitals
    case activity
    case biomech
    case body

    public var id: String { rawValue }
}

public struct MetricDefinition: Identifiable, Hashable, Codable, Sendable {
    public let id: String
    public let category: MetricCategoryID
    public let titleEN: String
    public let titleRU: String
    public let hkCodes: [String]
    public let defaultSelected: Bool

    public init(
        id: String,
        category: MetricCategoryID,
        titleEN: String,
        titleRU: String,
        hkCodes: [String],
        defaultSelected: Bool = true
    ) {
        self.id = id
        self.category = category
        self.titleEN = titleEN
        self.titleRU = titleRU
        self.hkCodes = hkCodes
        self.defaultSelected = defaultSelected
    }

    public func title(isRussian: Bool) -> String {
        isRussian ? titleRU : titleEN
    }
}

public enum MetricCatalog {
    public static let allMetrics: [MetricDefinition] = [
        // Heart
        MetricDefinition(
            id: "HKQuantityTypeIdentifierHeartRate",
            category: .heart,
            titleEN: "Heart Rate",
            titleRU: "Пульс",
            hkCodes: ["HKQuantityTypeIdentifierHeartRate"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierHeartRateVariabilitySDNN",
            category: .heart,
            titleEN: "HRV (SDNN)",
            titleRU: "ВСР (SDNN)",
            hkCodes: ["HKQuantityTypeIdentifierHeartRateVariabilitySDNN"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierRestingHeartRate",
            category: .heart,
            titleEN: "Resting Heart Rate",
            titleRU: "Пульс в покое",
            hkCodes: ["HKQuantityTypeIdentifierRestingHeartRate"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierWalkingHeartRateAverage",
            category: .heart,
            titleEN: "Walking HR Avg",
            titleRU: "Средний пульс при ходьбе",
            hkCodes: ["HKQuantityTypeIdentifierWalkingHeartRateAverage"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierVO2Max",
            category: .heart,
            titleEN: "Cardio Fitness (VO2Max)",
            titleRU: "Кардиовыносливость (VO2Max)",
            hkCodes: ["HKQuantityTypeIdentifierVO2Max"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierHeartRateRecoveryOneMinute",
            category: .heart,
            titleEN: "Heart Rate Recovery (1-min)",
            titleRU: "Восстановление пульса (1 мин)",
            hkCodes: ["HKQuantityTypeIdentifierHeartRateRecoveryOneMinute"]
        ),

        // Sleep
        MetricDefinition(
            id: "HKCategoryTypeIdentifierSleepAnalysis",
            category: .sleep,
            titleEN: "Sleep Analysis (Deep / Core / REM / Awake / InBed)",
            titleRU: "Анализ сна (Глубокий / Основной / REM / Бодрств. / В постели)",
            hkCodes: ["HKCategoryTypeIdentifierSleepAnalysis"]
        ),

        // Vitals
        MetricDefinition(
            id: "HKQuantityTypeIdentifierAppleSleepingWristTemperature",
            category: .vitals,
            titleEN: "Wrist Temperature",
            titleRU: "Температура запястья",
            hkCodes: ["HKQuantityTypeIdentifierAppleSleepingWristTemperature"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierRespiratoryRate",
            category: .vitals,
            titleEN: "Respiratory Rate",
            titleRU: "Частота дыхания",
            hkCodes: ["HKQuantityTypeIdentifierRespiratoryRate"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierOxygenSaturation",
            category: .vitals,
            titleEN: "Blood Oxygen (SpO2)",
            titleRU: "Кислород в крови (SpO2)",
            hkCodes: ["HKQuantityTypeIdentifierOxygenSaturation"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierAppleSleepingBreathingDisturbances",
            category: .vitals,
            titleEN: "Breathing Disturbances",
            titleRU: "Нарушения дыхания во сне",
            hkCodes: ["HKQuantityTypeIdentifierAppleSleepingBreathingDisturbances"]
        ),
        MetricDefinition(
            id: "blood_pressure",
            category: .vitals,
            titleEN: "Blood Pressure",
            titleRU: "Артериальное давление",
            hkCodes: [
                "HKQuantityTypeIdentifierBloodPressureSystolic",
                "HKQuantityTypeIdentifierBloodPressureDiastolic",
            ]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierBodyTemperature",
            category: .vitals,
            titleEN: "Body Temperature",
            titleRU: "Температура тела",
            hkCodes: ["HKQuantityTypeIdentifierBodyTemperature"]
        ),

        // Activity & Workouts
        MetricDefinition(
            id: "workout",
            category: .activity,
            titleEN: "Workouts (+ weather, laps, Effort Score)",
            titleRU: "Тренировки (+ погода, круги, нагрузка)",
            hkCodes: [
                "HKWorkoutTypeIdentifier",
                "HKQuantityTypeIdentifierWorkoutEffortScore",
                "HKQuantityTypeIdentifierEstimatedWorkoutEffortScore",
            ]
        ),
        MetricDefinition(
            id: "activity_rings",
            category: .activity,
            titleEN: "Activity Rings",
            titleRU: "Кольца активности",
            hkCodes: ["HKActivitySummary"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierStepCount",
            category: .activity,
            titleEN: "Steps",
            titleRU: "Шаги",
            hkCodes: ["HKQuantityTypeIdentifierStepCount"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierActiveEnergyBurned",
            category: .activity,
            titleEN: "Active Energy",
            titleRU: "Активная энергия",
            hkCodes: ["HKQuantityTypeIdentifierActiveEnergyBurned"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierBasalEnergyBurned",
            category: .activity,
            titleEN: "Basal Energy",
            titleRU: "Базальная энергия",
            hkCodes: ["HKQuantityTypeIdentifierBasalEnergyBurned"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierAppleExerciseTime",
            category: .activity,
            titleEN: "Exercise Time",
            titleRU: "Минуты упражнений",
            hkCodes: ["HKQuantityTypeIdentifierAppleExerciseTime"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierAppleStandTime",
            category: .activity,
            titleEN: "Stand Time",
            titleRU: "Время с разминкой",
            hkCodes: ["HKQuantityTypeIdentifierAppleStandTime"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierDistanceWalkingRunning",
            category: .activity,
            titleEN: "Walking + Running Distance",
            titleRU: "Дистанция ходьбы и бега",
            hkCodes: ["HKQuantityTypeIdentifierDistanceWalkingRunning"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierDistanceCycling",
            category: .activity,
            titleEN: "Cycling Distance",
            titleRU: "Дистанция велозаездов",
            hkCodes: ["HKQuantityTypeIdentifierDistanceCycling"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierDistanceSwimming",
            category: .activity,
            titleEN: "Swimming Distance",
            titleRU: "Дистанция плавания",
            hkCodes: ["HKQuantityTypeIdentifierDistanceSwimming"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierFlightsClimbed",
            category: .activity,
            titleEN: "Flights Climbed",
            titleRU: "Пролёты лестницы",
            hkCodes: ["HKQuantityTypeIdentifierFlightsClimbed"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierPhysicalEffort",
            category: .activity,
            titleEN: "Physical Effort",
            titleRU: "Физическое усилие",
            hkCodes: ["HKQuantityTypeIdentifierPhysicalEffort"]
        ),

        // Running, Cycling & Biomechanics
        MetricDefinition(
            id: "HKQuantityTypeIdentifierRunningPower",
            category: .biomech,
            titleEN: "Running Power",
            titleRU: "Мощность бега",
            hkCodes: ["HKQuantityTypeIdentifierRunningPower"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierRunningSpeed",
            category: .biomech,
            titleEN: "Running Speed",
            titleRU: "Скорость бега",
            hkCodes: ["HKQuantityTypeIdentifierRunningSpeed"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierRunningStrideLength",
            category: .biomech,
            titleEN: "Running Stride Length",
            titleRU: "Длина шага при беге",
            hkCodes: ["HKQuantityTypeIdentifierRunningStrideLength"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierRunningVerticalOscillation",
            category: .biomech,
            titleEN: "Vertical Oscillation",
            titleRU: "Вертикальные колебания",
            hkCodes: ["HKQuantityTypeIdentifierRunningVerticalOscillation"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierRunningGroundContactTime",
            category: .biomech,
            titleEN: "Ground Contact Time",
            titleRU: "Время контакта с землёй",
            hkCodes: ["HKQuantityTypeIdentifierRunningGroundContactTime"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierCyclingPower",
            category: .biomech,
            titleEN: "Cycling Power",
            titleRU: "Мощность на велосипеде",
            hkCodes: ["HKQuantityTypeIdentifierCyclingPower"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierCyclingCadence",
            category: .biomech,
            titleEN: "Cycling Cadence",
            titleRU: "Каденс на велосипеде",
            hkCodes: ["HKQuantityTypeIdentifierCyclingCadence"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierCyclingSpeed",
            category: .biomech,
            titleEN: "Cycling Speed",
            titleRU: "Скорость на велосипеде",
            hkCodes: ["HKQuantityTypeIdentifierCyclingSpeed"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierCyclingFunctionalThresholdPower",
            category: .biomech,
            titleEN: "Cycling FTP",
            titleRU: "FTP (велосипед)",
            hkCodes: ["HKQuantityTypeIdentifierCyclingFunctionalThresholdPower"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierSwimmingStrokeCount",
            category: .biomech,
            titleEN: "Swimming Strokes",
            titleRU: "Гребки при плавании",
            hkCodes: ["HKQuantityTypeIdentifierSwimmingStrokeCount"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierWalkingAsymmetryPercentage",
            category: .biomech,
            titleEN: "Walking Asymmetry",
            titleRU: "Асимметрия ходьбы",
            hkCodes: ["HKQuantityTypeIdentifierWalkingAsymmetryPercentage"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierWalkingSpeed",
            category: .biomech,
            titleEN: "Walking Speed",
            titleRU: "Скорость ходьбы",
            hkCodes: ["HKQuantityTypeIdentifierWalkingSpeed"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierWalkingDoubleSupportPercentage",
            category: .biomech,
            titleEN: "Walking Double Support",
            titleRU: "Двойная опора при ходьбе",
            hkCodes: ["HKQuantityTypeIdentifierWalkingDoubleSupportPercentage"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierAppleWalkingSteadiness",
            category: .biomech,
            titleEN: "Walking Steadiness",
            titleRU: "Устойчивость ходьбы",
            hkCodes: ["HKQuantityTypeIdentifierAppleWalkingSteadiness"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierWalkingStepLength",
            category: .biomech,
            titleEN: "Walking Step Length",
            titleRU: "Длина шага при ходьбе",
            hkCodes: ["HKQuantityTypeIdentifierWalkingStepLength"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierStairAscentSpeed",
            category: .biomech,
            titleEN: "Stair Ascent Speed",
            titleRU: "Скорость подъёма по лестнице",
            hkCodes: ["HKQuantityTypeIdentifierStairAscentSpeed"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierStairDescentSpeed",
            category: .biomech,
            titleEN: "Stair Descent Speed",
            titleRU: "Скорость спуска по лестнице",
            hkCodes: ["HKQuantityTypeIdentifierStairDescentSpeed"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierSixMinuteWalkTestDistance",
            category: .biomech,
            titleEN: "Six-Minute Walk Distance",
            titleRU: "Тест 6-минутной ходьбы",
            hkCodes: ["HKQuantityTypeIdentifierSixMinuteWalkTestDistance"]
        ),

        // Body, Cycle & Other
        MetricDefinition(
            id: "HKQuantityTypeIdentifierBodyMass",
            category: .body,
            titleEN: "Body Mass",
            titleRU: "Вес",
            hkCodes: ["HKQuantityTypeIdentifierBodyMass"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierBodyFatPercentage",
            category: .body,
            titleEN: "Body Fat %",
            titleRU: "Процент жира",
            hkCodes: ["HKQuantityTypeIdentifierBodyFatPercentage"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierLeanBodyMass",
            category: .body,
            titleEN: "Lean Body Mass",
            titleRU: "Мышечная масса",
            hkCodes: ["HKQuantityTypeIdentifierLeanBodyMass"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierBodyMassIndex",
            category: .body,
            titleEN: "Body Mass Index (BMI)",
            titleRU: "Индекс массы тела (ИМТ)",
            hkCodes: ["HKQuantityTypeIdentifierBodyMassIndex"]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierHeight",
            category: .body,
            titleEN: "Height",
            titleRU: "Рост",
            hkCodes: ["HKQuantityTypeIdentifierHeight"]
        ),
        MetricDefinition(
            id: "cycle_tracking",
            category: .body,
            titleEN: "Cycle Tracking",
            titleRU: "Отслеживание цикла",
            hkCodes: [
                "HKCategoryTypeIdentifierMenstrualFlow",
                "HKCategoryTypeIdentifierOvulationTestResult",
                "HKCategoryTypeIdentifierCervicalMucusQuality",
                "HKCategoryTypeIdentifierIntermenstrualBleeding",
                "HKQuantityTypeIdentifierBasalBodyTemperature",
            ]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierTimeInDaylight",
            category: .body,
            titleEN: "Time in Daylight",
            titleRU: "Время на дневном свету",
            hkCodes: ["HKQuantityTypeIdentifierTimeInDaylight"]
        ),
        MetricDefinition(
            id: "HKCategoryTypeIdentifierMindfulSession",
            category: .body,
            titleEN: "Mindful Sessions",
            titleRU: "Осознанность",
            hkCodes: ["HKCategoryTypeIdentifierMindfulSession"]
        ),
        MetricDefinition(
            id: "nutrition",
            category: .body,
            titleEN: "Nutrition (Calories, Macros, Water, Caffeine)",
            titleRU: "Питание (Калории, БЖУ, вода, кофеин)",
            hkCodes: [
                "HKQuantityTypeIdentifierDietaryEnergyConsumed",
                "HKQuantityTypeIdentifierDietaryProtein",
                "HKQuantityTypeIdentifierDietaryCarbohydrates",
                "HKQuantityTypeIdentifierDietaryFatTotal",
                "HKQuantityTypeIdentifierDietaryWater",
                "HKQuantityTypeIdentifierDietaryCaffeine",
            ]
        ),
        MetricDefinition(
            id: "audio_exposure",
            category: .body,
            titleEN: "Audio Exposure (Headphones & Ambient)",
            titleRU: "Уровень шума (наушники и среда)",
            hkCodes: [
                "HKQuantityTypeIdentifierHeadphoneAudioExposure",
                "HKQuantityTypeIdentifierEnvironmentalAudioExposure",
                "HKQuantityTypeIdentifierEnvironmentalSoundReduction",
            ]
        ),
        MetricDefinition(
            id: "HKQuantityTypeIdentifierNumberOfTimesFallen",
            category: .body,
            titleEN: "Number of Times Fallen",
            titleRU: "Количество падений",
            hkCodes: ["HKQuantityTypeIdentifierNumberOfTimesFallen"]
        ),
    ]

    public static var totalCount: Int { allMetrics.count }

    public static var allMetricIDs: Set<String> {
        Set(allMetrics.map(\.id))
    }

    public static var defaultSelectedIDs: Set<String> {
        Set(allMetrics.filter(\.defaultSelected).map(\.id))
    }

    public static func metrics(in category: MetricCategoryID) -> [MetricDefinition] {
        allMetrics.filter { $0.category == category }
    }

    public static func metric(id: String) -> MetricDefinition? {
        allMetrics.first { $0.id == id }
    }

    public static func hkCodes(for selectedIDs: Set<String>) -> Set<String> {
        var result = Set<String>()
        for metric in allMetrics where selectedIDs.contains(metric.id) {
            result.formUnion(metric.hkCodes)
        }
        return result
    }
}
