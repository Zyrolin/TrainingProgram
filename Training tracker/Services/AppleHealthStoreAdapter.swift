import Foundation
import HealthKit

@MainActor
final class AppleHealthStoreAdapter: HealthKitStoreProtocol {
    private let store = HKHealthStore()

    var isHealthDataAvailable: Bool {
        HKHealthStore.isHealthDataAvailable()
    }

    func requestAuthorization() async throws {
        let bodyMassType = HKQuantityType(.bodyMass)
        let heightType = HKQuantityType(.height)
        let workoutType = HKObjectType.workoutType()

        let typesToShare: Set<HKSampleType> = [bodyMassType, heightType, workoutType]
        let typesToRead: Set<HKObjectType> = [bodyMassType, heightType, workoutType]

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

    func saveStrengthWorkout(
        name: String,
        startDate: Date,
        durationSeconds: TimeInterval,
        totalVolumeKg: Double,
        exerciseCount: Int
    ) async throws {
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .traditionalStrengthTraining
        configuration.locationType = .indoor

        let safeDuration = max(60, durationSeconds)
        let endDate = startDate.addingTimeInterval(safeDuration)

        let builder = HKWorkoutBuilder(
            healthStore: store,
            configuration: configuration,
            device: .local()
        )
        try await builder.beginCollection(at: startDate)
        try await builder.addMetadata([
            HKMetadataKeyWorkoutBrandName: name,
            "TrainingTrackerTotalVolumeKg": totalVolumeKg,
            "TrainingTrackerExerciseCount": exerciseCount
        ])
        try await builder.endCollection(at: endDate)
        _ = try await builder.finishWorkout()
    }
}
