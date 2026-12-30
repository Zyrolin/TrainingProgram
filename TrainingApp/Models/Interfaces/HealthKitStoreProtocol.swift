import Foundation

@MainActor
protocol HealthKitStoreProtocol {
    var isHealthDataAvailable: Bool { get }

    func shouldRequestAuthorization() async -> Bool
    func requestAuthorization() async throws
    func fetchLatestBodyMassKg() async throws -> Double?
    func fetchLatestHeightCm() async throws -> Double?
    func saveBodyMassKg(_ kilograms: Double, date: Date) async throws
    func saveHeightCm(_ centimeters: Double, date: Date) async throws
    func saveStrengthWorkout(
        name: String,
        activityType: WorkoutHealthActivityType,
        startDate: Date,
        durationSeconds: TimeInterval,
        totalVolumeKg: Double,
        exerciseCount: Int
    ) async throws
    func beginLiveWorkout(
        activityType: WorkoutHealthActivityType,
        startDate: Date
    ) async throws
    func finishLiveWorkout(
        name: String,
        activityType: WorkoutHealthActivityType,
        startDate: Date,
        endDate: Date,
        totalVolumeKg: Double,
        exerciseCount: Int
    ) async throws
    func discardLiveWorkout()
    func fetchRecoverySnapshot(days: Int, now: Date) async throws -> HealthKitRecoverySnapshot
}

extension HealthKitStoreProtocol {
    func shouldRequestAuthorization() async -> Bool {
        true
    }

    func fetchRecoverySnapshot(days: Int, now: Date) async throws -> HealthKitRecoverySnapshot {
        .empty(now: now)
    }
    func saveStrengthWorkout(
        name: String,
        startDate: Date,
        durationSeconds: TimeInterval,
        totalVolumeKg: Double,
        exerciseCount: Int
    ) async throws {
        try await saveStrengthWorkout(
            name: name,
            activityType: .defaultType,
            startDate: startDate,
            durationSeconds: durationSeconds,
            totalVolumeKg: totalVolumeKg,
            exerciseCount: exerciseCount
        )
    }
}
