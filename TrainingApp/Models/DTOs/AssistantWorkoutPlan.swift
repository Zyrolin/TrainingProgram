import Foundation

struct AssistantWorkoutPlan: Identifiable, Equatable {
    let id: UUID
    let title: String
    let summary: String
    let focus: AssistantWorkoutFocus
    let exercises: [AssistantRecommendedExercise]

    init(
        id: UUID = UUID(),
        title: String,
        summary: String,
        focus: AssistantWorkoutFocus,
        exercises: [AssistantRecommendedExercise]
    ) {
        self.id = id
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        self.title = trimmedTitle.isEmpty ? focus.planTitle : trimmedTitle
        self.summary = summary.trimmingCharacters(in: .whitespacesAndNewlines)
        self.focus = focus
        self.exercises = exercises
    }

    var totalSetsCount: Int {
        exercises.reduce(0) { $0 + $1.sets }
    }

    func makeWorkoutDraftExercises(history: [WorkoutRecord] = []) -> [WorkoutDraftExercise] {
        exercises.map { $0.makeWorkoutDraftExercise(history: history) }
    }

    func makeTemplateExercises(history: [WorkoutRecord] = []) -> [Exercise] {
        exercises.map { $0.makeTemplateExercise(history: history) }
    }
}
