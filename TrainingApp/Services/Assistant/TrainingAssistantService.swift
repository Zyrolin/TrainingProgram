import Foundation
import Observation
import SwiftData

@Observable
final class TrainingAssistantService {
    private let primaryEngine: (any TrainingAssistantEngineProtocol)?
    private let fallbackEngine: any TrainingAssistantEngineProtocol

    private(set) var messages: [AssistantChatMessage] = []
    private(set) var isResponding = false

    init(
        primaryEngine: (any TrainingAssistantEngineProtocol)? = FoundationModelsAssistantEngine(),
        fallbackEngine: any TrainingAssistantEngineProtocol = DeterministicTrainingAssistantEngine(),
        includeWelcomeMessage: Bool = true
    ) {
        self.primaryEngine = primaryEngine
        self.fallbackEngine = fallbackEngine

        if includeWelcomeMessage {
            let mode = activeBackendMode
            self.messages = [
                AssistantChatMessage(
                    role: .assistant,
                    text: Self.makeWelcomeText(for: mode),
                    backendMode: mode
                )
            ]
        }
    }

    var activeBackendMode: AssistantBackendMode {
        if let primaryEngine, primaryEngine.isAvailable {
            return primaryEngine.backendMode
        }
        return fallbackEngine.backendMode
    }

    private static func makeWelcomeText(for mode: AssistantBackendMode) -> String {
        "Привіт! Я ваш офлайн-асистент тренувань (\(mode.badgeTitle)). Маю доступ до вашої локальної історії силових тренувань, стрибків і спринтів без жодних мережевих запитів.\n\nМожу порадити базові вправи, доповнити поточну сесію або згенерувати готовий план і зберегти його як шаблон."
    }

    func resetConversation() {
        let mode = activeBackendMode
        messages = [
            AssistantChatMessage(
                role: .assistant,
                text: Self.makeWelcomeText(for: mode),
                backendMode: mode
            )
        ]
    }

    @discardableResult
    func sendMessage(
        _ rawText: String,
        context: AssistantContextSnapshot
    ) async -> AssistantChatMessage? {
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isResponding else { return nil }

        let userMessage = AssistantChatMessage(
            role: .user,
            text: trimmed
        )
        messages.append(userMessage)
        isResponding = true
        defer { isResponding = false }

        let responseDraft = await resolveResponse(for: trimmed, context: context)
        let assistantMessage = AssistantChatMessage(
            role: .assistant,
            text: responseDraft.text,
            backendMode: responseDraft.backendMode,
            recommendedExercises: responseDraft.recommendedExercises,
            generatedPlan: responseDraft.generatedPlan
        )
        messages.append(assistantMessage)
        return assistantMessage
    }

    private func resolveResponse(
        for prompt: String,
        context: AssistantContextSnapshot
    ) async -> AssistantResponseDraft {
        if let primaryEngine, primaryEngine.isAvailable {
            if let primaryDraft = try? await primaryEngine.respond(to: prompt, context: context),
               !primaryDraft.text.isEmpty {
                return primaryDraft
            }
        }

        if let fallbackDraft = try? await fallbackEngine.respond(to: prompt, context: context),
           !fallbackDraft.text.isEmpty {
            return fallbackDraft
        }

        return AssistantResponseDraft(
            text: "Не вдалося сформувати рекомендацію. Спробуйте уточнити групу м'язів або оберіть одну зі швидких підказок.",
            backendMode: .deterministicCatalog
        )
    }

    /// Зберігає згенерований план тренування як стандартний SwiftData-запис `Template` з новими екземплярами `Exercise`.
    @discardableResult
    func savePlanAsTemplate(
        _ plan: AssistantWorkoutPlan,
        customName: String? = nil,
        history: [WorkoutRecord] = [],
        forMessageID messageID: UUID? = nil,
        in modelContext: ModelContext
    ) -> Template? {
        guard !plan.exercises.isEmpty else { return nil }

        let trimmedCustom = customName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let resolvedTitle = trimmedCustom.isEmpty ? plan.title : trimmedCustom
        let templateExercises = plan.makeTemplateExercises(history: history)
        guard !templateExercises.isEmpty else { return nil }

        let template = Template(name: resolvedTitle, exercises: templateExercises)
        modelContext.insert(template)
        try? modelContext.save()

        if let messageID,
           let index = messages.firstIndex(where: { $0.id == messageID }) {
            messages[index].savedTemplateName = template.name
        }

        return template
    }
}
