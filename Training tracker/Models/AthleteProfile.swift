import Foundation
import SwiftData
import UIKit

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
    static func dismissKeyboard() {
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
    }

    @MainActor
    @discardableResult
    static func saveBodyWeight(
        from input: String,
        existingProfile: AthleteProfile?,
        in modelContext: ModelContext,
        onDismissKeyboard: (() -> Void)? = nil
    ) -> BodyWeightSaveOutcome {
        if let onDismissKeyboard {
            onDismissKeyboard()
        } else {
            dismissKeyboard()
        }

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

