import Foundation

struct WorkoutDraftExercise: Identifiable, Equatable {
    let id: UUID
    var name: String
    var setDrafts: [WorkoutDraftSet]

    init(
        id: UUID = UUID(),
        name: String,
        setDrafts: [WorkoutDraftSet]
    ) {
        self.id = id
        self.name = name
        if setDrafts.isEmpty {
            self.setDrafts = [WorkoutDraftSet(weightInput: "", reps: 8)]
        } else {
            self.setDrafts = Array(setDrafts.prefix(30))
        }
    }

    init(
        id: UUID = UUID(),
        name: String,
        weight: Double,
        sets: Int,
        reps: Int
    ) {
        let formatted = Self.formatWeight(weight)
        self.init(
            id: id,
            name: name,
            setDrafts: Self.makeUniformSetDrafts(
                weightInput: formatted,
                sets: sets,
                reps: reps
            )
        )
    }

    init(
        id: UUID = UUID(),
        name: String,
        weightInput: String,
        sets: Int,
        reps: Int
    ) {
        self.init(
            id: id,
            name: name,
            setDrafts: Self.makeUniformSetDrafts(
                weightInput: weightInput,
                sets: sets,
                reps: reps
            )
        )
    }

    init(exercise: Exercise, overridingName: String? = nil) {
        let weights = exercise.resolvedSetWeights
        let repsList = exercise.resolvedSetReps
        let firstWeightText = Self.formatWeight(weights.first ?? exercise.weight)

        var builtSets: [WorkoutDraftSet] = []
        builtSets.reserveCapacity(weights.count)

        for (index, pair) in zip(weights, repsList).enumerated() {
            let weightText = Self.formatWeight(pair.0)
            let isCustomized = index > 0 && weightText != firstWeightText
            builtSets.append(
                WorkoutDraftSet(
                    weightInput: weightText,
                    reps: pair.1,
                    isWeightCustomized: isCustomized
                )
            )
        }

        self.init(
            name: overridingName ?? exercise.exerciseName,
            setDrafts: builtSets
        )
    }

    /// Сумісна властивість ваги 1-го підходу: запис сюди автоматично дублює вагу в усі незмінені вручну підходи.
    var weightInput: String {
        get { setDrafts.first?.weightInput ?? "" }
        set { updateSetWeight(at: 0, to: newValue) }
    }

    /// Кількість підходів (1...30). Збільшення додає підходи з вагою 1-го підходу.
    var sets: Int {
        get { max(1, setDrafts.count) }
        set { updateSetCount(newValue) }
    }

    /// Повторення 1-го підходу; запис встановлює однакову кількість повторень для всіх підходів.
    var reps: Int {
        get { setDrafts.first?.reps ?? 8 }
        set {
            let clamped = min(200, max(1, newValue))
            for index in setDrafts.indices {
                setDrafts[index].reps = clamped
            }
        }
    }

    var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Масив розпарсених ваг по кожному підходу або `nil`, якщо хоча б в одному підході введено некоректне число.
    var parsedSetWeights: [Double]? {
        guard !setDrafts.isEmpty else { return nil }
        var result: [Double] = []
        result.reserveCapacity(setDrafts.count)
        for draftSet in setDrafts {
            guard let weight = draftSet.parsedWeight else {
                return nil
            }
            result.append(weight)
        }
        return result
    }

    /// Максимальна розпарсена вага серед підходів або `nil`, якщо введення некоректне.
    var parsedWeight: Double? {
        guard let weights = parsedSetWeights else { return nil }
        return weights.max() ?? 0.0
    }

    var volume: Double {
        guard parsedSetWeights != nil else { return 0 }
        return setDrafts.reduce(0.0) { $0 + $1.volume }
    }

    var isValid: Bool {
        !trimmedName.isEmpty
            && !setDrafts.isEmpty
            && parsedSetWeights != nil
            && setDrafts.allSatisfy { $0.reps >= 1 }
    }

    /// Оновлює вагу конкретного підходу.
    /// Зміна 1-го підходу (`index == 0`) автоматично дублюється в усі підходи, які не змінювалися окремо.
    mutating func updateSetWeight(at index: Int, to newWeightInput: String) {
        guard setDrafts.indices.contains(index) else { return }

        if index == 0 {
            setDrafts[0].weightInput = newWeightInput
            setDrafts[0].isWeightCustomized = false
            let trimmedBase = newWeightInput.trimmingCharacters(in: .whitespacesAndNewlines)
            for otherIndex in 1..<setDrafts.count {
                if !setDrafts[otherIndex].isWeightCustomized {
                    setDrafts[otherIndex].weightInput = newWeightInput
                } else {
                    let trimmedOther = setDrafts[otherIndex].weightInput
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    if trimmedOther == trimmedBase {
                        setDrafts[otherIndex].isWeightCustomized = false
                    }
                }
            }
        } else {
            setDrafts[index].weightInput = newWeightInput
            let trimmedFirst = setDrafts[0].weightInput.trimmingCharacters(in: .whitespacesAndNewlines)
            let trimmedNew = newWeightInput.trimmingCharacters(in: .whitespacesAndNewlines)
            setDrafts[index].isWeightCustomized = (trimmedNew != trimmedFirst)
        }
    }

    mutating func updateSetReps(at index: Int, to newReps: Int) {
        guard setDrafts.indices.contains(index) else { return }
        setDrafts[index].reps = min(200, max(1, newReps))
    }

    mutating func updateSetCount(_ newCount: Int) {
        let clamped = min(30, max(1, newCount))
        if clamped > setDrafts.count {
            let firstWeight = setDrafts.first?.weightInput ?? ""
            let fallbackReps = setDrafts.last?.reps ?? 8
            let extraCount = clamped - setDrafts.count
            for _ in 0..<extraCount {
                setDrafts.append(
                    WorkoutDraftSet(
                        weightInput: firstWeight,
                        reps: fallbackReps,
                        isWeightCustomized: false
                    )
                )
            }
        } else if clamped < setDrafts.count {
            setDrafts.removeLast(setDrafts.count - clamped)
        }
    }

    func makeExercise() -> Exercise? {
        let cleanName = trimmedName
        guard !cleanName.isEmpty,
              let weights = parsedSetWeights,
              !setDrafts.isEmpty else {
            return nil
        }

        let repsList = setDrafts.map { max(1, $0.reps) }
        guard repsList.allSatisfy({ $0 >= 1 }) else {
            return nil
        }

        let representativeWeight = weights.max() ?? 0.0
        let representativeReps = repsList.first ?? 1

        return Exercise(
            exerciseName: cleanName,
            weight: representativeWeight,
            sets: setDrafts.count,
            reps: representativeReps,
            setWeights: weights,
            setReps: repsList
        )
    }

    static func makeUniformSetDrafts(
        weightInput: String = "",
        sets: Int = 3,
        reps: Int = 8
    ) -> [WorkoutDraftSet] {
        let clampedSets = min(30, max(1, sets))
        let clampedReps = min(200, max(1, reps))
        return (0..<clampedSets).map { _ in
            WorkoutDraftSet(
                weightInput: weightInput,
                reps: clampedReps,
                isWeightCustomized: false
            )
        }
    }

    /// Повертає підходи з останнього виконання вправи в історії (або дефолтні порожні підходи, якщо вправа нова).
    static func prefilledSetDrafts(
        for exerciseName: String,
        history: [WorkoutRecord],
        fallbackSets: Int = 3,
        fallbackReps: Int = 8
    ) -> (sets: [WorkoutDraftSet], didPrefillFromHistory: Bool) {
        if let latest = WorkoutAnalytics.latestExecutedExercise(named: exerciseName, in: history) {
            return (WorkoutDraftExercise(exercise: latest).setDrafts, true)
        }
        return (
            makeUniformSetDrafts(weightInput: "", sets: fallbackSets, reps: fallbackReps),
            false
        )
    }

    /// Формує чернетку тренування з шаблону, підтягуючи ваги й повтори з останнього виконання кожної вправи (якщо `history` передано).
    static func from(
        template: Template,
        history: [WorkoutRecord] = []
    ) -> [WorkoutDraftExercise] {
        template.execrcises.map { templateExercise in
            if !history.isEmpty,
               let latest = WorkoutAnalytics.latestExecutedExercise(
                   named: templateExercise.exerciseName,
                   in: history
               ) {
                return WorkoutDraftExercise(
                    exercise: latest,
                    overridingName: templateExercise.exerciseName
                )
            }
            return WorkoutDraftExercise(exercise: templateExercise)
        }
    }

    /// Формує чернетку для повторення раніше виконаного тренування, підтягуючи актуальні ваги й повтори з останнього виконання кожної вправи.
    static func from(
        repeatingWorkout workout: WorkoutRecord,
        history: [WorkoutRecord] = []
    ) -> [WorkoutDraftExercise] {
        workout.exercises.map { workoutExercise in
            if !history.isEmpty,
               let latest = WorkoutAnalytics.latestExecutedExercise(
                   named: workoutExercise.exerciseName,
                   in: history
               ) {
                return WorkoutDraftExercise(
                    exercise: latest,
                    overridingName: workoutExercise.exerciseName
                )
            }
            return WorkoutDraftExercise(exercise: workoutExercise)
        }
    }

    /// Точне відображення збереженого тренування для екрана редагування `EditWorkoutView`.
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
