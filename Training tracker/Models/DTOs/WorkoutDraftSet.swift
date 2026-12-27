import Foundation

/// Чернетка одного робочого підходу вправи з окремою вагою та кількістю повторень.
struct WorkoutDraftSet: Identifiable, Equatable {
    let id: UUID
    var weightInput: String
    var reps: Int
    /// Позначає, що користувач вручну змінив вагу цього підходу окремо від першого підходу.
    var isWeightCustomized: Bool

    init(
        id: UUID = UUID(),
        weightInput: String = "",
        reps: Int = 8,
        isWeightCustomized: Bool = false
    ) {
        self.id = id
        self.weightInput = weightInput
        self.reps = min(200, max(1, reps))
        self.isWeightCustomized = isWeightCustomized
    }

    var parsedWeight: Double? {
        let trimmed = weightInput.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return 0.0
        }
        guard let value = SprintStopwatch.parseDecimal(trimmed),
              value.isFinite,
              value >= 0 else {
            return nil
        }
        return value
    }

    var volume: Double {
        guard let weight = parsedWeight, reps > 0 else { return 0 }
        return weight * Double(reps)
    }
}
