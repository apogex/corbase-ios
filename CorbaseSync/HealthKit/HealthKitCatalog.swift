import CorbaseSyncCore
import Foundation
import HealthKit

struct QuantityTypeSpec: @unchecked Sendable {
    let type: HKQuantityType
    let unit: HKUnit
    let unitLabel: String
    let scaleToPercent: Bool
}

enum HealthKitCatalog {
    private struct UnitCache: @unchecked Sendable {
        let countMin = HKUnit.count().unitDivided(by: .minute())
        let vo2Unit = HKUnit.literUnit(with: .milli)
            .unitDivided(by: HKUnit.gramUnit(with: .kilo))
            .unitDivided(by: .minute())
        let effortUnit = HKUnit.kilocalorie()
            .unitDivided(by: .hour())
            .unitDivided(by: HKUnit.gramUnit(with: .kilo))
        let kmPerHour = HKUnit.meterUnit(with: .kilo).unitDivided(by: .hour())
        let metersPerSecond = HKUnit.meter().unitDivided(by: .second())
    }

    private static let units = UnitCache()

    static func objectTypes(for hkCodes: Set<String>, includeGPX: Bool) -> Set<HKObjectType> {
        var types = Set<HKObjectType>()
        for code in hkCodes {
            if code == "HKWorkoutTypeIdentifier" {
                types.insert(HKObjectType.workoutType())
                if includeGPX {
                    types.insert(HKSeriesType.workoutRoute())
                }
            } else if code == "HKActivitySummary" {
                types.insert(HKObjectType.activitySummaryType())
            } else if let qType = quantityType(for: code) {
                types.insert(qType.type)
            } else if let cType = categoryType(for: code) {
                types.insert(cType)
            }
        }
        return types
    }

    static func quantityType(for code: String) -> QuantityTypeSpec? {
        let countMin = units.countMin
        let vo2Unit = units.vo2Unit
        let effortUnit = units.effortUnit

        switch code {
        case "HKQuantityTypeIdentifierHeartRate":
            return makeQ(.heartRate, countMin, "bpm")
        case "HKQuantityTypeIdentifierHeartRateVariabilitySDNN":
            return makeQ(.heartRateVariabilitySDNN, .secondUnit(with: .milli), "ms")
        case "HKQuantityTypeIdentifierRestingHeartRate":
            return makeQ(.restingHeartRate, countMin, "bpm")
        case "HKQuantityTypeIdentifierWalkingHeartRateAverage":
            return makeQ(.walkingHeartRateAverage, countMin, "bpm")
        case "HKQuantityTypeIdentifierVO2Max":
            return makeQ(.vo2Max, vo2Unit, "mL/kg·min")
        case "HKQuantityTypeIdentifierHeartRateRecoveryOneMinute":
            return makeQ(.heartRateRecoveryOneMinute, countMin, "bpm")
        case "HKQuantityTypeIdentifierAppleSleepingWristTemperature":
            return makeQ(.appleSleepingWristTemperature, .degreeCelsius(), "°C")
        case "HKQuantityTypeIdentifierRespiratoryRate":
            return makeQ(.respiratoryRate, countMin, "br/min")
        case "HKQuantityTypeIdentifierOxygenSaturation":
            return makeQ(.oxygenSaturation, .percent(), "%", scaleToPercent: true)
        case "HKQuantityTypeIdentifierAppleSleepingBreathingDisturbances":
            if #available(iOS 18.0, *) {
                return makeQ(.appleSleepingBreathingDisturbances, .count(), "count/hr")
            }
            return nil
        case "HKQuantityTypeIdentifierBloodPressureSystolic":
            return makeQ(.bloodPressureSystolic, .millimeterOfMercury(), "mmHg")
        case "HKQuantityTypeIdentifierBloodPressureDiastolic":
            return makeQ(.bloodPressureDiastolic, .millimeterOfMercury(), "mmHg")
        case "HKQuantityTypeIdentifierBodyTemperature":
            return makeQ(.bodyTemperature, .degreeCelsius(), "°C")
        case "HKQuantityTypeIdentifierStepCount":
            return makeQ(.stepCount, .count(), "steps")
        case "HKQuantityTypeIdentifierActiveEnergyBurned":
            return makeQ(.activeEnergyBurned, .kilocalorie(), "kcal")
        case "HKQuantityTypeIdentifierBasalEnergyBurned":
            return makeQ(.basalEnergyBurned, .kilocalorie(), "kcal")
        case "HKQuantityTypeIdentifierAppleExerciseTime":
            return makeQ(.appleExerciseTime, .minute(), "min")
        case "HKQuantityTypeIdentifierAppleStandTime":
            return makeQ(.appleStandTime, .minute(), "min")
        case "HKQuantityTypeIdentifierDistanceWalkingRunning":
            return makeQ(.distanceWalkingRunning, .meterUnit(with: .kilo), "km")
        case "HKQuantityTypeIdentifierDistanceCycling":
            return makeQ(.distanceCycling, .meterUnit(with: .kilo), "km")
        case "HKQuantityTypeIdentifierDistanceSwimming":
            return makeQ(.distanceSwimming, .meterUnit(with: .kilo), "km")
        case "HKQuantityTypeIdentifierFlightsClimbed":
            return makeQ(.flightsClimbed, .count(), "flights")
        case "HKQuantityTypeIdentifierPhysicalEffort":
            return makeQ(.physicalEffort, effortUnit, "kcal/hr·kg")
        case "HKQuantityTypeIdentifierRunningPower":
            return makeQ(.runningPower, .watt(), "W")
        case "HKQuantityTypeIdentifierRunningSpeed":
            return makeQ(.runningSpeed, units.kmPerHour, "km/h")
        case "HKQuantityTypeIdentifierRunningStrideLength":
            return makeQ(.runningStrideLength, .meter(), "m")
        case "HKQuantityTypeIdentifierRunningVerticalOscillation":
            return makeQ(.runningVerticalOscillation, .meterUnit(with: .centi), "cm")
        case "HKQuantityTypeIdentifierRunningGroundContactTime":
            return makeQ(.runningGroundContactTime, .secondUnit(with: .milli), "ms")
        case "HKQuantityTypeIdentifierCyclingPower":
            return makeQ(.cyclingPower, .watt(), "W")
        case "HKQuantityTypeIdentifierCyclingCadence":
            return makeQ(.cyclingCadence, countMin, "rpm")
        case "HKQuantityTypeIdentifierCyclingSpeed":
            return makeQ(.cyclingSpeed, units.kmPerHour, "km/h")
        case "HKQuantityTypeIdentifierCyclingFunctionalThresholdPower":
            return makeQ(.cyclingFunctionalThresholdPower, .watt(), "W")
        case "HKQuantityTypeIdentifierSwimmingStrokeCount":
            return makeQ(.swimmingStrokeCount, .count(), "strokes")
        case "HKQuantityTypeIdentifierWalkingAsymmetryPercentage":
            return makeQ(.walkingAsymmetryPercentage, .percent(), "%", scaleToPercent: true)
        case "HKQuantityTypeIdentifierWalkingSpeed":
            return makeQ(.walkingSpeed, units.kmPerHour, "km/h")
        case "HKQuantityTypeIdentifierWalkingDoubleSupportPercentage":
            return makeQ(.walkingDoubleSupportPercentage, .percent(), "%", scaleToPercent: true)
        case "HKQuantityTypeIdentifierAppleWalkingSteadiness":
            return makeQ(.appleWalkingSteadiness, .percent(), "%", scaleToPercent: true)
        case "HKQuantityTypeIdentifierWalkingStepLength":
            return makeQ(.walkingStepLength, .meterUnit(with: .centi), "cm")
        case "HKQuantityTypeIdentifierStairAscentSpeed":
            return makeQ(.stairAscentSpeed, units.metersPerSecond, "m/s")
        case "HKQuantityTypeIdentifierStairDescentSpeed":
            return makeQ(.stairDescentSpeed, units.metersPerSecond, "m/s")
        case "HKQuantityTypeIdentifierSixMinuteWalkTestDistance":
            return makeQ(.sixMinuteWalkTestDistance, .meterUnit(with: .kilo), "km")
        case "HKQuantityTypeIdentifierBodyMass":
            return makeQ(.bodyMass, .gramUnit(with: .kilo), "kg")
        case "HKQuantityTypeIdentifierBodyFatPercentage":
            return makeQ(.bodyFatPercentage, .percent(), "%", scaleToPercent: true)
        case "HKQuantityTypeIdentifierLeanBodyMass":
            return makeQ(.leanBodyMass, .gramUnit(with: .kilo), "kg")
        case "HKQuantityTypeIdentifierBodyMassIndex":
            return makeQ(.bodyMassIndex, .count(), "kg/m²")
        case "HKQuantityTypeIdentifierHeight":
            return makeQ(.height, .meterUnit(with: .centi), "cm")
        case "HKQuantityTypeIdentifierBasalBodyTemperature":
            return makeQ(.basalBodyTemperature, .degreeCelsius(), "°C")
        case "HKQuantityTypeIdentifierTimeInDaylight":
            return makeQ(.timeInDaylight, .minute(), "min")
        case "HKQuantityTypeIdentifierDietaryEnergyConsumed":
            return makeQ(.dietaryEnergyConsumed, .kilocalorie(), "kcal")
        case "HKQuantityTypeIdentifierDietaryProtein":
            return makeQ(.dietaryProtein, .gram(), "g")
        case "HKQuantityTypeIdentifierDietaryCarbohydrates":
            return makeQ(.dietaryCarbohydrates, .gram(), "g")
        case "HKQuantityTypeIdentifierDietaryFatTotal":
            return makeQ(.dietaryFatTotal, .gram(), "g")
        case "HKQuantityTypeIdentifierDietaryWater":
            return makeQ(.dietaryWater, .literUnit(with: .milli), "mL")
        case "HKQuantityTypeIdentifierDietaryCaffeine":
            return makeQ(.dietaryCaffeine, .gramUnit(with: .milli), "mg")
        case "HKQuantityTypeIdentifierHeadphoneAudioExposure":
            return makeQ(.headphoneAudioExposure, .decibelAWeightedSoundPressureLevel(), "dBASPL")
        case "HKQuantityTypeIdentifierEnvironmentalAudioExposure":
            return makeQ(.environmentalAudioExposure, .decibelAWeightedSoundPressureLevel(), "dBASPL")
        case "HKQuantityTypeIdentifierEnvironmentalSoundReduction":
            return makeQ(.environmentalSoundReduction, .decibelAWeightedSoundPressureLevel(), "dBASPL")
        case "HKQuantityTypeIdentifierNumberOfTimesFallen":
            return makeQ(.numberOfTimesFallen, .count(), "count")
        case "HKQuantityTypeIdentifierWorkoutEffortScore":
            if #available(iOS 18.0, *) {
                return makeQ(.workoutEffortScore, .appleEffortScore(), "RPE")
            }
            return nil
        case "HKQuantityTypeIdentifierEstimatedWorkoutEffortScore":
            if #available(iOS 18.0, *) {
                return makeQ(.estimatedWorkoutEffortScore, .appleEffortScore(), "RPE")
            }
            return nil
        default:
            return nil
        }
    }

    static func categoryType(for code: String) -> HKCategoryType? {
        switch code {
        case "HKCategoryTypeIdentifierSleepAnalysis":
            return HKCategoryType.categoryType(forIdentifier: .sleepAnalysis)
        case "HKCategoryTypeIdentifierMenstrualFlow":
            return HKCategoryType.categoryType(forIdentifier: .menstrualFlow)
        case "HKCategoryTypeIdentifierOvulationTestResult":
            return HKCategoryType.categoryType(forIdentifier: .ovulationTestResult)
        case "HKCategoryTypeIdentifierCervicalMucusQuality":
            return HKCategoryType.categoryType(forIdentifier: .cervicalMucusQuality)
        case "HKCategoryTypeIdentifierIntermenstrualBleeding":
            return HKCategoryType.categoryType(forIdentifier: .intermenstrualBleeding)
        case "HKCategoryTypeIdentifierMindfulSession":
            return HKCategoryType.categoryType(forIdentifier: .mindfulSession)
        case "HKCategoryTypeIdentifierAppleStandHour":
            return HKCategoryType.categoryType(forIdentifier: .appleStandHour)
        default:
            return nil
        }
    }

    static func sleepStage(from rawValue: Int) -> SleepStage? {
        guard let value = HKCategoryValueSleepAnalysis(rawValue: rawValue) else {
            return nil
        }
        switch value {
        case .asleepDeep: return .deep
        case .asleepCore: return .core
        case .asleepREM: return .rem
        case .awake: return .awake
        case .inBed: return .inBed
        case .asleepUnspecified: return .sleep
        @unknown default: return .sleep
        }
    }

    static func categoryText(code: String, rawValue: Int) -> String {
        switch code {
        case "HKCategoryTypeIdentifierMenstrualFlow":
            guard let value = HKCategoryValueMenstrualFlow(rawValue: rawValue) else {
                return String(rawValue)
            }
            switch value {
            case .unspecified: return "unspecified"
            case .light: return "light"
            case .medium: return "medium"
            case .heavy: return "heavy"
            case .none: return "none"
            @unknown default: return String(rawValue)
            }
        case "HKCategoryTypeIdentifierOvulationTestResult":
            guard let value = HKCategoryValueOvulationTestResult(rawValue: rawValue) else {
                return String(rawValue)
            }
            switch value {
            case .negative: return "negative"
            case .luteinizingHormoneSurge: return "positive"
            case .indeterminate: return "indeterminate"
            case .estrogenSurge: return "high"
            @unknown default: return String(rawValue)
            }
        case "HKCategoryTypeIdentifierCervicalMucusQuality":
            guard let value = HKCategoryValueCervicalMucusQuality(rawValue: rawValue) else {
                return String(rawValue)
            }
            switch value {
            case .dry: return "dry"
            case .sticky: return "sticky"
            case .creamy: return "creamy"
            case .watery: return "watery"
            case .eggWhite: return "eggWhite"
            @unknown default: return String(rawValue)
            }
        case "HKCategoryTypeIdentifierAppleStandHour":
            guard let value = HKCategoryValueAppleStandHour(rawValue: rawValue) else {
                return String(rawValue)
            }
            switch value {
            case .stood: return "HKCategoryValueAppleStandHourStood"
            case .idle: return "HKCategoryValueAppleStandHourIdle"
            @unknown default: return String(rawValue)
            }
        default:
            return String(rawValue)
        }
    }

    static func workoutActivityTypeString(_ type: HKWorkoutActivityType) -> String {
        switch type {
        case .americanFootball: return "HKWorkoutActivityTypeAmericanFootball"
        case .archery: return "HKWorkoutActivityTypeArchery"
        case .australianFootball: return "HKWorkoutActivityTypeAustralianFootball"
        case .badminton: return "HKWorkoutActivityTypeBadminton"
        case .baseball: return "HKWorkoutActivityTypeBaseball"
        case .basketball: return "HKWorkoutActivityTypeBasketball"
        case .bowling: return "HKWorkoutActivityTypeBowling"
        case .boxing: return "HKWorkoutActivityTypeBoxing"
        case .climbing: return "HKWorkoutActivityTypeClimbing"
        case .cricket: return "HKWorkoutActivityTypeCricket"
        case .crossTraining: return "HKWorkoutActivityTypeCrossTraining"
        case .curling: return "HKWorkoutActivityTypeCurling"
        case .cycling: return "HKWorkoutActivityTypeCycling"
        case .dance: return "HKWorkoutActivityTypeDance"
        case .danceInspiredTraining: return "HKWorkoutActivityTypeDanceInspiredTraining"
        case .elliptical: return "HKWorkoutActivityTypeElliptical"
        case .equestrianSports: return "HKWorkoutActivityTypeEquestrianSports"
        case .fencing: return "HKWorkoutActivityTypeFencing"
        case .fishing: return "HKWorkoutActivityTypeFishing"
        case .functionalStrengthTraining: return "HKWorkoutActivityTypeFunctionalStrengthTraining"
        case .golf: return "HKWorkoutActivityTypeGolf"
        case .gymnastics: return "HKWorkoutActivityTypeGymnastics"
        case .handball: return "HKWorkoutActivityTypeHandball"
        case .hiking: return "HKWorkoutActivityTypeHiking"
        case .hockey: return "HKWorkoutActivityTypeHockey"
        case .hunting: return "HKWorkoutActivityTypeHunting"
        case .lacrosse: return "HKWorkoutActivityTypeLacrosse"
        case .martialArts: return "HKWorkoutActivityTypeMartialArts"
        case .mindAndBody: return "HKWorkoutActivityTypeMindAndBody"
        case .mixedMetabolicCardioTraining: return "HKWorkoutActivityTypeMixedMetabolicCardioTraining"
        case .paddleSports: return "HKWorkoutActivityTypePaddleSports"
        case .play: return "HKWorkoutActivityTypePlay"
        case .preparationAndRecovery: return "HKWorkoutActivityTypePreparationAndRecovery"
        case .racquetball: return "HKWorkoutActivityTypeRacquetball"
        case .rowing: return "HKWorkoutActivityTypeRowing"
        case .rugby: return "HKWorkoutActivityTypeRugby"
        case .running: return "HKWorkoutActivityTypeRunning"
        case .sailing: return "HKWorkoutActivityTypeSailing"
        case .skatingSports: return "HKWorkoutActivityTypeSkatingSports"
        case .snowSports: return "HKWorkoutActivityTypeSnowSports"
        case .soccer: return "HKWorkoutActivityTypeSoccer"
        case .softball: return "HKWorkoutActivityTypeSoftball"
        case .squash: return "HKWorkoutActivityTypeSquash"
        case .stairClimbing: return "HKWorkoutActivityTypeStairClimbing"
        case .surfingSports: return "HKWorkoutActivityTypeSurfingSports"
        case .swimming: return "HKWorkoutActivityTypeSwimming"
        case .tableTennis: return "HKWorkoutActivityTypeTableTennis"
        case .tennis: return "HKWorkoutActivityTypeTennis"
        case .trackAndField: return "HKWorkoutActivityTypeTrackAndField"
        case .traditionalStrengthTraining: return "HKWorkoutActivityTypeTraditionalStrengthTraining"
        case .volleyball: return "HKWorkoutActivityTypeVolleyball"
        case .walking: return "HKWorkoutActivityTypeWalking"
        case .waterFitness: return "HKWorkoutActivityTypeWaterFitness"
        case .waterPolo: return "HKWorkoutActivityTypeWaterPolo"
        case .waterSports: return "HKWorkoutActivityTypeWaterSports"
        case .wrestling: return "HKWorkoutActivityTypeWrestling"
        case .yoga: return "HKWorkoutActivityTypeYoga"
        case .barre: return "HKWorkoutActivityTypeBarre"
        case .coreTraining: return "HKWorkoutActivityTypeCoreTraining"
        case .crossCountrySkiing: return "HKWorkoutActivityTypeCrossCountrySkiing"
        case .downhillSkiing: return "HKWorkoutActivityTypeDownhillSkiing"
        case .flexibility: return "HKWorkoutActivityTypeFlexibility"
        case .highIntensityIntervalTraining: return "HKWorkoutActivityTypeHighIntensityIntervalTraining"
        case .jumpRope: return "HKWorkoutActivityTypeJumpRope"
        case .kickboxing: return "HKWorkoutActivityTypeKickboxing"
        case .pilates: return "HKWorkoutActivityTypePilates"
        case .snowboarding: return "HKWorkoutActivityTypeSnowboarding"
        case .stairs: return "HKWorkoutActivityTypeStairs"
        case .stepTraining: return "HKWorkoutActivityTypeStepTraining"
        case .wheelchairWalkPace: return "HKWorkoutActivityTypeWheelchairWalkPace"
        case .wheelchairRunPace: return "HKWorkoutActivityTypeWheelchairRunPace"
        case .taiChi: return "HKWorkoutActivityTypeTaiChi"
        case .mixedCardio: return "HKWorkoutActivityTypeMixedCardio"
        case .handCycling: return "HKWorkoutActivityTypeHandCycling"
        case .discSports: return "HKWorkoutActivityTypeDiscSports"
        case .fitnessGaming: return "HKWorkoutActivityTypeFitnessGaming"
        case .cardioDance: return "HKWorkoutActivityTypeCardioDance"
        case .socialDance: return "HKWorkoutActivityTypeSocialDance"
        case .pickleball: return "HKWorkoutActivityTypePickleball"
        case .cooldown: return "HKWorkoutActivityTypeCooldown"
        case .swimBikeRun: return "HKWorkoutActivityTypeSwimBikeRun"
        case .transition: return "HKWorkoutActivityTypeTransition"
        case .underwaterDiving: return "HKWorkoutActivityTypeUnderwaterDiving"
        case .other: return "HKWorkoutActivityTypeOther"
        @unknown default: return "HKWorkoutActivityTypeOther"
        }
    }

    static func workoutEventTypeString(_ type: HKWorkoutEventType) -> String {
        switch type {
        case .pause: return "pause"
        case .resume: return "resume"
        case .lap: return "lap"
        case .marker: return "marker"
        case .motionPaused: return "motion_paused"
        case .motionResumed: return "motion_resumed"
        case .segment: return "segment"
        case .pauseOrResumeRequest: return "pause_or_resume_request"
        @unknown default: return "unknown"
        }
    }

    private static func makeQ(
        _ id: HKQuantityTypeIdentifier,
        _ unit: HKUnit,
        _ unitLabel: String,
        scaleToPercent: Bool = false
    ) -> QuantityTypeSpec? {
        guard let type = HKQuantityType.quantityType(forIdentifier: id) else { return nil }
        return QuantityTypeSpec(type: type, unit: unit, unitLabel: unitLabel, scaleToPercent: scaleToPercent)
    }
}
