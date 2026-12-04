import Foundation
import SwiftData

@Model
class AthleteProfile {
    var id: UUID
    var bodyWeightKg: Double?
    var updatedAt: Date
    var name: String = "Тренування"
    var totalWeight: Double = 0.0

    init(
        id: UUID = UUID(),
        bodyWeightKg: Double? = nil,
        updatedAt: Date = Date(),
        name: String = "Атлет",
        totalWeight: Double = 0.0
    ) {
        self.id = id
        self.bodyWeightKg = bodyWeightKg
        self.updatedAt = updatedAt
        self.name = name
        self.totalWeight = totalWeight
    }
}
