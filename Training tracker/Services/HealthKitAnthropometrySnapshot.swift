import Foundation

struct HealthKitAnthropometrySnapshot: Equatable {
    let heightCm: Double?
    let bodyWeightKg: Double?
    let fetchedAt: Date

    init(
        heightCm: Double?,
        bodyWeightKg: Double?,
        fetchedAt: Date = Date()
    ) {
        self.heightCm = heightCm
        self.bodyWeightKg = bodyWeightKg
        self.fetchedAt = fetchedAt
    }

    var hasAnyValue: Bool {
        heightCm != nil || bodyWeightKg != nil
    }
}
