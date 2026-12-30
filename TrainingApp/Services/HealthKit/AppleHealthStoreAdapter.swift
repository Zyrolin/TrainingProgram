import Foundation
import HealthKit

@MainActor
final class AppleHealthStoreAdapter: HealthKitStoreProtocol {
    static let errorDomain = "PET.Training-tracker.HealthKit"
    static let shareUsageDescriptionKey = "NSHealthShareUsageDescription"
    static let updateUsageDescriptionKey = "NSHealthUpdateUsageDescription"

    private let store = HKHealthStore()
    private var activeWorkoutBuilder: HKWorkoutBuilder?
    private var activeWorkoutStartDate: Date?

    var isHealthDataAvailable: Bool {
        HKHealthStore.isHealthDataAvailable()
    }

    private var shareSampleTypes: Set<HKSampleType> {
        [
            HKQuantityType(.bodyMass),
            HKQuantityType(.height),
            HKObjectType.workoutType()
        ]
    }

    private var readObjectTypes: Set<HKObjectType> {
        [
            HKQuantityType(.bodyMass),
            HKQuantityType(.height),
            HKObjectType.workoutType(),
            HKCategoryType(.sleepAnalysis),
            HKQuantityType(.heartRateVariabilitySDNN),
            HKQuantityType(.restingHeartRate)
        ]
    }

    /// Перевіряє наявність обов'язкових ключів приватності в `Info.plist` перед викликом Objective-C API `HKHealthStore`,
    /// щоб унеможливити неперехоплений `NSInvalidArgumentException` (`SIGABRT`).
    static func validateUsageDescriptions(
        in infoDictionary: [String: Any]?,
        requireShare: Bool = true,
        requireUpdate: Bool = true
    ) throws {
        if requireShare {
            let shareText = (infoDictionary?[shareUsageDescriptionKey] as? String)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !shareText.isEmpty else {
                throw NSError(
                    domain: errorDomain,
                    code: 1001,
                    userInfo: [
                        NSLocalizedDescriptionKey: "Відсутній опис доступу на читання Apple Здоров'я (\(shareUsageDescriptionKey)) у налаштуваннях додатку."
                    ]
                )
            }
        }

        if requireUpdate {
            let updateText = (infoDictionary?[updateUsageDescriptionKey] as? String)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !updateText.isEmpty else {
                throw NSError(
                    domain: errorDomain,
                    code: 1002,
                    userInfo: [
                        NSLocalizedDescriptionKey: "Відсутній опис доступу на запис в Apple Здоров'я (\(updateUsageDescriptionKey)) у налаштуваннях додатку."
                    ]
                )
            }
        }
    }

    /// Нормалізує часовий інтервал тренування так, щоб щойно завершене тренування не мало часу закінчення в майбутньому.
    static func resolvedWorkoutInterval(
        recordedDate: Date,
        durationSeconds: TimeInterval,
        now: Date = Date()
    ) -> (start: Date, end: Date) {
        let safeDuration = max(60, durationSeconds.isFinite ? durationSeconds : 60)
        let proposedEnd = recordedDate.addingTimeInterval(safeDuration)
        if proposedEnd > now {
            let end = max(recordedDate, now)
            return (start: end.addingTimeInterval(-safeDuration), end: end)
        } else {
            return (start: recordedDate, end: proposedEnd)
        }
    }

    func shouldRequestAuthorization() async -> Bool {
        guard isHealthDataAvailable else { return false }
        guard let status = try? await store.statusForAuthorizationRequest(
            toShare: shareSampleTypes,
            read: readObjectTypes
        ) else {
            return true
        }
        return status == .shouldRequest
    }

    func requestAuthorization() async throws {
        let typesToShare = shareSampleTypes
        let typesToRead = readObjectTypes

        try Self.validateUsageDescriptions(
            in: Bundle.main.infoDictionary,
            requireShare: !typesToRead.isEmpty,
            requireUpdate: !typesToShare.isEmpty
        )

        try await store.requestAuthorization(toShare: typesToShare, read: typesToRead)
    }

    func fetchLatestBodyMassKg() async throws -> Double? {
        let bodyMassType = HKQuantityType(.bodyMass)
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: bodyMassType)],
            sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)],
            limit: 1
        )
        let samples = try await descriptor.result(for: store)
        guard let value = samples.first?.quantity.doubleValue(for: .gramUnit(with: .kilo)),
              value.isFinite,
              value > 0 else {
            return nil
        }
        return (value * 10).rounded() / 10
    }

    func fetchLatestHeightCm() async throws -> Double? {
        let heightType = HKQuantityType(.height)
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: heightType)],
            sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)],
            limit: 1
        )
        let samples = try await descriptor.result(for: store)
        guard let value = samples.first?.quantity.doubleValue(for: .meterUnit(with: .centi)),
              value.isFinite,
              value > 0 else {
            return nil
        }
        return (value * 10).rounded() / 10
    }

    func saveBodyMassKg(_ kilograms: Double, date: Date) async throws {
        let type = HKQuantityType(.bodyMass)
        let quantity = HKQuantity(unit: .gramUnit(with: .kilo), doubleValue: kilograms)
        let sample = HKQuantitySample(type: type, quantity: quantity, start: date, end: date)
        try await store.save(sample)
    }

    func saveHeightCm(_ centimeters: Double, date: Date) async throws {
        let type = HKQuantityType(.height)
        let quantity = HKQuantity(unit: .meterUnit(with: .centi), doubleValue: centimeters)
        let sample = HKQuantitySample(type: type, quantity: quantity, start: date, end: date)
        try await store.save(sample)
    }

    func beginLiveWorkout(
        activityType: WorkoutHealthActivityType,
        startDate: Date
    ) async throws {
        activeWorkoutBuilder?.discardWorkout()
        activeWorkoutBuilder = nil

        let configuration = HKWorkoutConfiguration()
        configuration.activityType = activityType.hkActivityType
        configuration.locationType = activityType.locationType

        let builder = HKWorkoutBuilder(
            healthStore: store,
            configuration: configuration,
            device: .local()
        )
        try await builder.beginCollection(at: startDate)
        activeWorkoutBuilder = builder
        activeWorkoutStartDate = startDate
    }

    func finishLiveWorkout(
        name: String,
        activityType: WorkoutHealthActivityType,
        startDate: Date,
        endDate: Date,
        totalVolumeKg: Double,
        exerciseCount: Int
    ) async throws {
        let resolvedStart = activeWorkoutStartDate ?? startDate
        let resolvedEnd = max(resolvedStart.addingTimeInterval(1), endDate)
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedName = trimmedName.isEmpty ? activityType.title : trimmedName
        let safeVolume = totalVolumeKg.isFinite ? max(0, totalVolumeKg) : 0
        let safeExerciseCount = max(0, exerciseCount)

        if let builder = activeWorkoutBuilder {
            activeWorkoutBuilder = nil
            activeWorkoutStartDate = nil
            try await builder.addMetadata([
                HKMetadataKeyWorkoutBrandName: resolvedName,
                "TrainingTrackerTotalVolumeKg": safeVolume,
                "TrainingTrackerExerciseCount": safeExerciseCount
            ])
            try await builder.endCollection(at: resolvedEnd)
            _ = try await builder.finishWorkout()
        } else {
            try await saveStrengthWorkout(
                name: resolvedName,
                activityType: activityType,
                startDate: resolvedStart,
                durationSeconds: resolvedEnd.timeIntervalSince(resolvedStart),
                totalVolumeKg: safeVolume,
                exerciseCount: safeExerciseCount
            )
        }
    }

    func discardLiveWorkout() {
        activeWorkoutBuilder?.discardWorkout()
        activeWorkoutBuilder = nil
        activeWorkoutStartDate = nil
    }

    /// Об'єднує перекривні інтервали сну з різних джерел (наприклад, Apple Watch + iPhone), повертаючи сумарну тривалість у годинах без подвійного підрахунку.
    static func mergeAndSumDurationHours(_ intervals: [(start: Date, end: Date)]) -> Double {
        let valid = intervals
            .filter { $0.end > $0.start }
            .sorted { lhs, rhs in
                if lhs.start != rhs.start {
                    return lhs.start < rhs.start
                }
                return lhs.end < rhs.end
            }

        guard var current = valid.first else { return 0 }
        var totalSeconds: TimeInterval = 0

        for next in valid.dropFirst() {
            if next.start <= current.end {
                if next.end > current.end {
                    current.end = next.end
                }
            } else {
                totalSeconds += current.end.timeIntervalSince(current.start)
                current = next
            }
        }
        totalSeconds += current.end.timeIntervalSince(current.start)
        return min(24.0, max(0, totalSeconds / 3600.0))
    }

    func fetchRecoverySnapshot(days: Int = 7, now: Date = Date()) async throws -> HealthKitRecoverySnapshot {
        let calendar = Calendar.current
        let safeDays = max(1, min(30, days))
        let todayStart = calendar.startOfDay(for: now)
        let windowStart = calendar.date(byAdding: .day, value: -(safeDays - 1), to: todayStart) ?? todayStart
        let sleepQueryStart = calendar.date(byAdding: .hour, value: -14, to: windowStart) ?? windowStart
        let baselineStart = calendar.date(byAdding: .day, value: -30, to: todayStart) ?? windowStart

        let sleepType = HKCategoryType(.sleepAnalysis)
        let hrvType = HKQuantityType(.heartRateVariabilitySDNN)
        let restingHRType = HKQuantityType(.restingHeartRate)

        let sleepPredicate = HKQuery.predicateForSamples(withStart: sleepQueryStart, end: now, options: [])
        let baselinePredicate = HKQuery.predicateForSamples(withStart: baselineStart, end: now, options: [])

        let sleepDescriptor = HKSampleQueryDescriptor(
            predicates: [.categorySample(type: sleepType, predicate: sleepPredicate)],
            sortDescriptors: [SortDescriptor(\.endDate, order: .forward)]
        )
        let hrvDescriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: hrvType, predicate: baselinePredicate)],
            sortDescriptors: [SortDescriptor(\.endDate, order: .forward)]
        )
        let rhrDescriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: restingHRType, predicate: baselinePredicate)],
            sortDescriptors: [SortDescriptor(\.endDate, order: .forward)]
        )

        let sleepSamples = (try? await sleepDescriptor.result(for: store)) ?? []
        let hrvSamples = (try? await hrvDescriptor.result(for: store)) ?? []
        let rhrSamples = (try? await rhrDescriptor.result(for: store)) ?? []

        var asleepIntervalsByDay: [Date: [(start: Date, end: Date)]] = [:]
        var deepRemIntervalsByDay: [Date: [(start: Date, end: Date)]] = [:]

        for sample in sleepSamples {
            guard let state = HKCategoryValueSleepAnalysis(rawValue: sample.value) else {
                continue
            }
            let isAsleep: Bool
            let isRestorative: Bool
            switch state {
            case .asleepUnspecified, .asleepCore:
                isAsleep = true
                isRestorative = false
            case .asleepDeep, .asleepREM:
                isAsleep = true
                isRestorative = true
            case .inBed, .awake:
                isAsleep = false
                isRestorative = false
            @unknown default:
                isAsleep = false
                isRestorative = false
            }

            guard isAsleep else { continue }
            let wakeDay = calendar.startOfDay(for: sample.endDate)
            guard wakeDay >= windowStart && wakeDay <= todayStart else { continue }

            asleepIntervalsByDay[wakeDay, default: []].append((sample.startDate, sample.endDate))
            if isRestorative {
                deepRemIntervalsByDay[wakeDay, default: []].append((sample.startDate, sample.endDate))
            }
        }

        let msUnit = HKUnit.secondUnit(with: .milli)
        var hrvValuesByDay: [Date: [Double]] = [:]
        var allBaselineHRV: [Double] = []

        for sample in hrvSamples {
            let value = sample.quantity.doubleValue(for: msUnit)
            guard value.isFinite, value > 0 else { continue }
            allBaselineHRV.append(value)
            let day = calendar.startOfDay(for: sample.endDate)
            if day >= windowStart && day <= todayStart {
                hrvValuesByDay[day, default: []].append(value)
            }
        }

        let bpmUnit = HKUnit.count().unitDivided(by: .minute())
        var rhrValuesByDay: [Date: [Double]] = [:]
        var allBaselineRHR: [Double] = []

        for sample in rhrSamples {
            let value = sample.quantity.doubleValue(for: bpmUnit)
            guard value.isFinite, value > 0 else { continue }
            allBaselineRHR.append(value)
            let day = calendar.startOfDay(for: sample.endDate)
            if day >= windowStart && day <= todayStart {
                rhrValuesByDay[day, default: []].append(value)
            }
        }

        var dailyMetrics: [DailyHealthRecoveryMetrics] = []
        dailyMetrics.reserveCapacity(safeDays)

        for offset in 0..<safeDays {
            guard let day = calendar.date(byAdding: .day, value: offset, to: windowStart) else {
                continue
            }
            let sleepIntervals = asleepIntervalsByDay[day] ?? []
            let sleepHours: Double? = sleepIntervals.isEmpty
                ? nil
                : (Self.mergeAndSumDurationHours(sleepIntervals) * 100).rounded() / 100

            let restorativeIntervals = deepRemIntervalsByDay[day] ?? []
            let deepRemHours: Double? = restorativeIntervals.isEmpty
                ? nil
                : (Self.mergeAndSumDurationHours(restorativeIntervals) * 100).rounded() / 100

            let dayHRVs = hrvValuesByDay[day] ?? []
            let avgHRV: Double? = dayHRVs.isEmpty
                ? nil
                : ((dayHRVs.reduce(0.0, +) / Double(dayHRVs.count)) * 10).rounded() / 10

            let dayRHRs = rhrValuesByDay[day] ?? []
            let avgRHR: Double? = dayRHRs.isEmpty
                ? nil
                : ((dayRHRs.reduce(0.0, +) / Double(dayRHRs.count)) * 10).rounded() / 10

            dailyMetrics.append(
                DailyHealthRecoveryMetrics(
                    date: day,
                    sleepHours: sleepHours,
                    deepAndRemHours: deepRemHours,
                    hrvSDNNms: avgHRV,
                    restingHeartRateBpm: avgRHR
                )
            )
        }

        let baselineHRV: Double? = allBaselineHRV.isEmpty
            ? nil
            : ((allBaselineHRV.reduce(0.0, +) / Double(allBaselineHRV.count)) * 10).rounded() / 10
        let baselineRHR: Double? = allBaselineRHR.isEmpty
            ? nil
            : ((allBaselineRHR.reduce(0.0, +) / Double(allBaselineRHR.count)) * 10).rounded() / 10

        return HealthKitRecoverySnapshot(
            dailyMetrics: dailyMetrics,
            baselineHRVms: baselineHRV,
            baselineRestingHRBpm: baselineRHR,
            fetchedAt: now
        )
    }

    func saveStrengthWorkout(
        name: String,
        activityType: WorkoutHealthActivityType,
        startDate: Date,
        durationSeconds: TimeInterval,
        totalVolumeKg: Double,
        exerciseCount: Int
    ) async throws {
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = activityType.hkActivityType
        configuration.locationType = activityType.locationType

        let interval = Self.resolvedWorkoutInterval(
            recordedDate: startDate,
            durationSeconds: durationSeconds
        )
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedName = trimmedName.isEmpty ? activityType.title : trimmedName
        let safeVolume = totalVolumeKg.isFinite ? max(0, totalVolumeKg) : 0
        let safeExerciseCount = max(0, exerciseCount)

        let builder = HKWorkoutBuilder(
            healthStore: store,
            configuration: configuration,
            device: .local()
        )
        try await builder.beginCollection(at: interval.start)
        try await builder.addMetadata([
            HKMetadataKeyWorkoutBrandName: resolvedName,
            "TrainingTrackerTotalVolumeKg": safeVolume,
            "TrainingTrackerExerciseCount": safeExerciseCount
        ])
        try await builder.endCollection(at: interval.end)
        _ = try await builder.finishWorkout()
    }
}
