import Foundation

struct WorkoutDraftExercise: Identifiable, Equatable {
    let id: UUID
    var name: String
    var weightInput: String
    var sets: Int
    var reps: Int

    init(
        id: UUID = UUID(),
        name: String,
        weight: Double,
        sets: Int,
        reps: Int
    ) {
        self.id = id
        self.name = name
        self.weightInput = Self.formatWeight(weight)
        self.sets = max(1, sets)
        self.reps = max(1, reps)
    }

    init(
        id: UUID = UUID(),
        name: String,
        weightInput: String,
        sets: Int,
        reps: Int
    ) {
        self.id = id
        self.name = name
        self.weightInput = weightInput
        self.sets = max(1, sets)
        self.reps = max(1, reps)
    }

    init(exercise: Exercise) {
        self.init(
            name: exercise.exerciseName,
            weight: exercise.weight,
            sets: exercise.sets,
            reps: exercise.reps
        )
    }

    var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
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
        guard let weight = parsedWeight, sets > 0, reps > 0 else { return 0 }
        return weight * Double(sets * reps)
    }

    var isValid: Bool {
        !trimmedName.isEmpty && parsedWeight != nil && sets >= 1 && reps >= 1
    }

    func makeExercise() -> Exercise? {
        let cleanName = trimmedName
        guard !cleanName.isEmpty,
              let weight = parsedWeight,
              sets >= 1,
              reps >= 1 else {
            return nil
        }
        return Exercise(
            exerciseName: cleanName,
            weight: weight,
            sets: sets,
            reps: reps
        )
    }

    static func from(template: Template) -> [WorkoutDraftExercise] {
        template.execrcises.map { WorkoutDraftExercise(exercise: $0) }
    }

    static func from(workout: WorkoutRecord) -> [WorkoutDraftExercise] {
        workout.exercises.map { WorkoutDraftExercise(exercise: $0) }
    }

    static func totalVolume(for drafts: [WorkoutDraftExercise]) -> Double {
        drafts.reduce(0.0) { $0 + $1.volume }
    }

    static func formatWeight(_ weight: Double) -> String {
        guard weight != 0 else { return "0" }
        if weight.truncatingRemainder(dividingBy: 1) == 0 {
            return String(Int(weight))
        }
        return String(format: "%.1f", weight)
    }
}
