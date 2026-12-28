import Foundation

struct AssistantChatMessage: Identifiable, Equatable {
    let id: UUID
    let role: AssistantMessageRole
    let text: String
    let createdAt: Date
    let backendMode: AssistantBackendMode?
    let recommendedExercises: [AssistantRecommendedExercise]
    var generatedPlan: AssistantWorkoutPlan?
    var savedTemplateName: String?

    init(
        id: UUID = UUID(),
        role: AssistantMessageRole,
        text: String,
        createdAt: Date = Date(),
        backendMode: AssistantBackendMode? = nil,
        recommendedExercises: [AssistantRecommendedExercise] = [],
        generatedPlan: AssistantWorkoutPlan? = nil,
        savedTemplateName: String? = nil
    ) {
        self.id = id
        self.role = role
        self.text = text
        self.createdAt = createdAt
        self.backendMode = backendMode
        self.recommendedExercises = recommendedExercises
        self.generatedPlan = generatedPlan
        self.savedTemplateName = savedTemplateName
    }
}
