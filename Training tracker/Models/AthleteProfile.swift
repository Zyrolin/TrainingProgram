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
enum BodyWeightSaveOutcome: Equatable {
    case saved(Double)
    case invalidInput
}

extension AthleteProfile {
    @MainActor
    static func parseBodyWeight(_ input: String) -> Double? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let value = SprintStopwatch.parseDecimal(trimmed),
              value.isFinite,
              value > 0 else {
            return nil
        }
        return value
    }

    @MainActor
    @discardableResult
    static func saveBodyWeight(
        from input: String,
        existingProfile: AthleteProfile?,
        in modelContext: ModelContext
    ) -> BodyWeightSaveOutcome {
        guard let parsedWeight = parseBodyWeight(input) else {
            return .invalidInput
        }

        if let existing = existingProfile {
            existing.bodyWeightKg = parsedWeight
            existing.updatedAt = Date()
        } else {
            let profile = AthleteProfile(bodyWeightKg: parsedWeight)
            modelContext.insert(profile)
        }
        try? modelContext.save()
        return .saved(parsedWeight)
    }
}

