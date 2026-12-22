import Foundation

@MainActor
protocol HealthKitStoreProtocol {
    var isHealthDataAvailable: Bool { get }

    func requestAuthorization() async throws
    func fetchLatestBodyMassKg() async throws -> Double?
    func fetchLatestHeightCm() async throws -> Double?
    func saveBodyMassKg(_ kilograms: Double, date: Date) async throws
    func saveHeightCm(_ centimeters: Double, date: Date) async throws
    func saveStrengthWorkout(
        name: String,
        startDate: Date,
        durationSeconds: TimeInterval,
        totalVolumeKg: Double,
        exerciseCount: Int
    ) async throws
}
