import Foundation

protocol TrainingAssistantEngineProtocol {
    var backendMode: AssistantBackendMode { get }
    var isAvailable: Bool { get }

    func respond(
        to userMessage: String,
        context: AssistantContextSnapshot
    ) async throws -> AssistantResponseDraft
}
