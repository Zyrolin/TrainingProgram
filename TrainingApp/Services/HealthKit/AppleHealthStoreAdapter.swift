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

    func requestAuthorization() async throws {
        let bodyMassType = HKQuantityType(.bodyMass)
        let heightType = HKQuantityType(.height)
        let workoutType = HKObjectType.workoutType()

        let typesToShare: Set<HKSampleType> = [bodyMassType, heightType, workoutType]
        let typesToRead: Set<HKObjectType> = [bodyMassType, heightType, workoutType]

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
