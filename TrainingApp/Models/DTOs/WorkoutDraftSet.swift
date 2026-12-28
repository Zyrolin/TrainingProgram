import Foundation

/// Чернетка одного робочого підходу вправи з окремою вагою, цільовим показником (повтори / секунди / метри) та станом виконання.
struct WorkoutDraftSet: Identifiable, Equatable {
    let id: UUID
    var weightInput: String
    var reps: Int
    var isCompleted: Bool

    init(
        id: UUID = UUID(),
        weightInput: String = "",
        reps: Int = 8,
        isCompleted: Bool = false
    ) {
        self.id = id
        self.weightInput = weightInput
        self.reps = min(10_000, max(1, reps))
        self.isCompleted = isCompleted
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

    func tonnage(for measurementType: ExerciseMeasurementType) -> Double {
        guard measurementType.usesWeight,
              let weight = parsedWeight,
              reps > 0 else {
            return 0.0
        }
        return measurementType.setTonnage(weight: weight, targetValue: reps)
    }

    var volume: Double {
        tonnage(for: .weightAndReps)
    }
}
