import Foundation
import SwiftData

struct WorkoutAnalytics {
    private init() {}

    static func normalizedExerciseKey(_ name: String) -> String {
        name
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "uk_UA"))
    }

    /// Повертає останнє збережене виконання вправи з історії тренувань (за датою тренування).
    static func latestExecutedExercise(
        named exerciseName: String,
        in workouts: [WorkoutRecord]
    ) -> Exercise? {
        let targetKey = normalizedExerciseKey(exerciseName)
        guard !targetKey.isEmpty else { return nil }

        let latestFirst = workouts.sorted { $0.date > $1.date }
        for workout in latestFirst {
            let matching = workout.exercises.filter {
                normalizedExerciseKey($0.exerciseName) == targetKey
            }
            if let bestMatch = matching.max(by: { $0.totalVolume < $1.totalVolume }) {
                return bestMatch
            }
        }
        return nil
    }

    static func uniqueExerciseNames(
        from workouts: [WorkoutRecord],
        templates: [Template] = []
    ) -> [String] {
        var displayNameByKey: [String: String] = [:]

        for workout in workouts {
            for exercise in workout.exercises {
                let trimmed = exercise.exerciseName.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { continue }
                let key = normalizedExerciseKey(trimmed)
                if displayNameByKey[key] == nil {
                    displayNameByKey[key] = trimmed
                }
            }
        }

        for template in templates {
            for exercise in template.execrcises {
                let trimmed = exercise.exerciseName.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { continue }
                let key = normalizedExerciseKey(trimmed)
                if displayNameByKey[key] == nil {
                    displayNameByKey[key] = trimmed
                }
            }
        }

        let ukLocale = Locale(identifier: "uk_UA")
        return displayNameByKey.values.sorted {
            $0.compare($1, locale: ukLocale) == .orderedAscending
        }
    }

    static func chronologicalWorkouts(
        _ workouts: [WorkoutRecord],
        startDate: Date? = nil
    ) -> [WorkoutRecord] {
        let filtered: [WorkoutRecord]
        if let startDate {
            filtered = workouts.filter { $0.date >= startDate }
        } else {
            filtered = workouts
        }
        return filtered.sorted { $0.date < $1.date }
    }

    static func exerciseProgress(
        for exerciseName: String,
        in workouts: [WorkoutRecord],
        startDate: Date? = nil
    ) -> [ExerciseProgressPoint] {
        let targetKey = normalizedExerciseKey(exerciseName)
        guard !targetKey.isEmpty else { return [] }

        let orderedWorkouts = chronologicalWorkouts(workouts, startDate: startDate)
        var points: [ExerciseProgressPoint] = []

        for workout in orderedWorkouts {
            let matching = workout.exercises.filter {
                normalizedExerciseKey($0.exerciseName) == targetKey
            }
            guard !matching.isEmpty else { continue }

            let maxWeight = matching.map(\.maxSetWeight).max() ?? 0
            let volume = matching.reduce(0.0) {
                $0 + $1.totalVolume
            }

            points.append(
                ExerciseProgressPoint(
                    id: workout.id,
                    date: workout.date,
                    workoutName: workout.name,
                    maxWeight: maxWeight,
                    totalVolume: volume
                )
            )
        }

        return points
    }

    @discardableResult
    static func createWorkout(
        name: String,
        date: Date = Date(),
        drafts: [WorkoutDraftExercise],
        defaultName: String = "Силове тренування",
        in modelContext: ModelContext
    ) -> WorkoutRecord? {
        guard !drafts.isEmpty else { return nil }

        var builtExercises: [Exercise] = []
        builtExercises.reserveCapacity(drafts.count)
        for draft in drafts {
            guard let exercise = draft.makeExercise() else {
                return nil
            }
            builtExercises.append(exercise)
        }

        let cleanTitle = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedName = cleanTitle.isEmpty ? defaultName : cleanTitle

        let workout = WorkoutRecord(
            id: UUID(),
            exercises: builtExercises,
            date: date,
            name: resolvedName
        )
        modelContext.insert(workout)
        try? modelContext.save()
        return workout
    }

    @discardableResult
    static func updateWorkout(
        _ workout: WorkoutRecord,
        name: String,
        date: Date,
        drafts: [WorkoutDraftExercise],
        defaultName: String = "Силове тренування",
        in modelContext: ModelContext
    ) -> Bool {
        guard !drafts.isEmpty else { return false }

        var newExercises: [Exercise] = []
        newExercises.reserveCapacity(drafts.count)
        for draft in drafts {
            guard let exercise = draft.makeExercise() else {
                return false
            }
            newExercises.append(exercise)
        }

        let oldExercises = workout.exercises
        workout.exercises = []
        for old in oldExercises {
            modelContext.delete(old)
        }

        let cleanTitle = name.trimmingCharacters(in: .whitespacesAndNewlines)
        workout.name = cleanTitle.isEmpty ? defaultName : cleanTitle
        workout.date = date
        workout.exercises = newExercises
        workout.recalculateTotalWeight()

        try? modelContext.save()
        return true
    }

    @discardableResult
    static func updateTemplate(
        _ template: Template,
        name: String,
        drafts: [WorkoutDraftExercise],
        in modelContext: ModelContext
    ) -> Bool {
        let cleanTitle = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty else { return false }

        var newExercises: [Exercise] = []
        newExercises.reserveCapacity(drafts.count)
        for draft in drafts {
            guard let exercise = draft.makeExercise() else {
                return false
            }
            newExercises.append(exercise)
        }

        let oldExercises = template.execrcises
        template.execrcises = []
        for old in oldExercises {
            modelContext.delete(old)
        }

        template.name = cleanTitle
        template.execrcises = newExercises

        try? modelContext.save()
        return true
    }
}
