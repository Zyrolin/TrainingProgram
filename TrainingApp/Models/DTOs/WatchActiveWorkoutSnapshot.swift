import Foundation

struct WatchActiveWorkoutSnapshot: Codable, Equatable {
    nonisolated static let payloadKey = "watchActiveWorkoutSnapshotData"

    let revision: Int
    let updatedAt: Date
    let workoutTitle: String
    let isTimerActive: Bool
    let timerStartedAt: Date?
    let activityTypeTitle: String
    let totalVolumeKg: Double
    var exercises: [WatchWorkoutExerciseItem]

    var hasActiveContent: Bool {
        isTimerActive || !exercises.isEmpty
    }

    var totalSetsCount: Int {
        exercises.reduce(0) { $0 + $1.sets.count }
    }

    var completedSetsCount: Int {
        exercises.reduce(0) { $0 + $1.completedSetsCount }
    }

    var completedExercisesCount: Int {
        exercises.reduce(0) { $0 + ($1.isCompleted ? 1 : 0) }
    }

    static func empty(revision: Int = 0, now: Date = Date()) -> WatchActiveWorkoutSnapshot {
        WatchActiveWorkoutSnapshot(
            revision: revision,
            updatedAt: now,
            workoutTitle: "",
            isTimerActive: false,
            timerStartedAt: nil,
            activityTypeTitle: WorkoutHealthActivityType.defaultType.title,
            totalVolumeKg: 0,
            exercises: []
        )
    }

    static func from(
        revision: Int,
        workoutTitle: String,
        isTimerActive: Bool,
        timerStartedAt: Date?,
        activityType: WorkoutHealthActivityType,
        draftExercises: [WorkoutDraftExercise],
        now: Date = Date()
    ) -> WatchActiveWorkoutSnapshot {
        let validDrafts = draftExercises.filter { !$0.trimmedName.isEmpty }
        let items = validDrafts.map { draft in
            let setItems = draft.setDrafts.enumerated().map { offset, draftSet in
                WatchWorkoutSetItem(
                    id: draftSet.id,
                    index: offset + 1,
                    weightDisplay: draft.measurementType.usesWeight ? draftSet.weightInput : "",
                    targetValue: draftSet.reps,
                    isCompleted: draftSet.isCompleted
                )
            }
            return WatchWorkoutExerciseItem(
                id: draft.id,
                name: draft.trimmedName,
                equipmentShortName: draft.equipment.shortName,
                measurementUnitLabel: draft.measurementType.targetUnitLabel,
                usesWeight: draft.measurementType.usesWeight,
                sets: setItems
            )
        }

        let trimmedTitle = workoutTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedTitle = trimmedTitle.isEmpty ? "Поточне тренування" : trimmedTitle

        return WatchActiveWorkoutSnapshot(
            revision: revision,
            updatedAt: now,
            workoutTitle: resolvedTitle,
            isTimerActive: isTimerActive,
            timerStartedAt: timerStartedAt,
            activityTypeTitle: activityType.title,
            totalVolumeKg: WorkoutDraftExercise.totalVolume(for: validDrafts),
            exercises: items
        )
    }
}
