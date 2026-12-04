import Foundation
import SwiftData

@Model
class AthleteProfile {
    var id: UUID
    var bodyWeightKg: Double?
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        bodyWeightKg: Double? = nil,
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.bodyWeightKg = bodyWeightKg
        self.updatedAt = updatedAt
    }
}
