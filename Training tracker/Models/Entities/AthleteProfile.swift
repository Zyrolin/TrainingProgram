import Foundation
import SwiftData
import UIKit

@Model
class AthleteProfile {
    var id: UUID = UUID()
    var name: String? = nil
    var heightCm: Double? = nil
    var bodyWeightKg: Double?
    var updatedAt: Date = Date()

    init(
        id: UUID = UUID(),
        name: String? = nil,
        heightCm: Double? = nil,
        bodyWeightKg: Double? = nil,
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = Self.normalizeName(name)
        self.heightCm = heightCm
        self.bodyWeightKg = bodyWeightKg
        self.updatedAt = updatedAt
    }

    /// Індекс маси тіла (кг/м²), якщо задано і зріст, і вагу.
    var bmi: Double? {
        guard let heightCm, heightCm > 0,
              let bodyWeightKg, bodyWeightKg > 0 else {
            return nil
        }
        let heightMeters = heightCm / 100.0
        return bodyWeightKg / (heightMeters * heightMeters)
    }
}

extension AthleteProfile {
    static func normalizeName(_ input: String?) -> String? {
        guard let trimmed = input?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }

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
    static func parseHeightCm(_ input: String) -> Double? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let value = SprintStopwatch.parseDecimal(trimmed),
              value.isFinite,
              value >= 50,
              value <= 260 else {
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

    @MainActor
    @discardableResult
    static func saveProfile(
        nameInput: String,
        heightInput: String,
        weightInput: String,
        existingProfile: AthleteProfile?,
        in modelContext: ModelContext,
        onDismissKeyboard: (() -> Void)? = nil
    ) -> AthleteProfileSaveOutcome {
        if let onDismissKeyboard {
            onDismissKeyboard()
        } else {
            dismissKeyboard()
        }

        let normalizedName = normalizeName(nameInput)
        let trimmedHeight = heightInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedWeight = weightInput.trimmingCharacters(in: .whitespacesAndNewlines)

        let parsedHeight: Double?
        if trimmedHeight.isEmpty {
            parsedHeight = nil
        } else if let validHeight = parseHeightCm(trimmedHeight) {
            parsedHeight = validHeight
        } else {
            return .invalidHeight
        }

        let parsedWeight: Double?
        if trimmedWeight.isEmpty {
            parsedWeight = nil
        } else if let validWeight = parseBodyWeight(trimmedWeight) {
            parsedWeight = validWeight
        } else {
            return .invalidWeight
        }

        guard normalizedName != nil || parsedHeight != nil || parsedWeight != nil else {
            return .emptyProfile
        }

        if let existing = existingProfile {
            existing.name = normalizedName
            if let parsedHeight {
                existing.heightCm = parsedHeight
            } else if trimmedHeight.isEmpty {
                existing.heightCm = nil
            }
            if let parsedWeight {
                existing.bodyWeightKg = parsedWeight
            } else if trimmedWeight.isEmpty {
                existing.bodyWeightKg = nil
            }
            existing.updatedAt = Date()
        } else {
            let profile = AthleteProfile(
                name: normalizedName,
                heightCm: parsedHeight,
                bodyWeightKg: parsedWeight
            )
            modelContext.insert(profile)
        }

        try? modelContext.save()
        return .saved(name: normalizedName, heightCm: parsedHeight, bodyWeightKg: parsedWeight)
    }
}
