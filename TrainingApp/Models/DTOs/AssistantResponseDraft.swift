import Foundation

struct AssistantResponseDraft: Equatable {
    let text: String
    let backendMode: AssistantBackendMode
    let recommendedExercises: [AssistantRecommendedExercise]
    let generatedPlan: AssistantWorkoutPlan?

    init(
        text: String,
        backendMode: AssistantBackendMode,
        recommendedExercises: [AssistantRecommendedExercise] = [],
        generatedPlan: AssistantWorkoutPlan? = nil
    ) {
        self.text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        self.backendMode = backendMode
        self.recommendedExercises = recommendedExercises
        self.generatedPlan = generatedPlan
    }
}
