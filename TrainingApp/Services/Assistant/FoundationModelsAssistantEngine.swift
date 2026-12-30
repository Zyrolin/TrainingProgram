import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

struct FoundationModelsAssistantEngine: TrainingAssistantEngineProtocol {
    var backendMode: AssistantBackendMode { .appleIntelligence }

    var isAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            if case .available = SystemLanguageModel.default.availability {
                return true
            }
        }
        #endif
        return false
    }

    func respond(
        to userMessage: String,
        context: AssistantContextSnapshot
    ) async throws -> AssistantResponseDraft {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            guard case .available = SystemLanguageModel.default.availability else {
                throw TrainingAssistantError.modelUnavailable
            }
            return try await generateWithFoundationModel(
                userMessage: userMessage,
                context: context
            )
        }
        #endif
        throw TrainingAssistantError.modelUnavailable
    }

    #if canImport(FoundationModels)
    @available(iOS 26.0, *)
    private func generateWithFoundationModel(
        userMessage: String,
        context: AssistantContextSnapshot
    ) async throws -> AssistantResponseDraft {
        let intent = AssistantPromptAnalyzer.classify(userMessage)
        let prompt = buildContextualPrompt(userMessage: userMessage, intent: intent, context: context)

        // Для загальних запитань (техніка, відпочинок, привітання) відповідаємо звичайним текстом без шаблонів і карток вправ
        if intent == .generalCoachingQuestion {
            let plainInstructions = """
            Ти — персональний офлайн-тренер із силової підготовки, стрибків і спринту в застосунку Training tracker.
            Відповідай ВИКЛЮЧНО українською мовою, коротко, професійно та по суті запитання.
            НЕ генеруй готовий шаблон або програму тренування, якщо користувач про це не просив.
            """
            let plainSession = LanguageModelSession(instructions: plainInstructions)
            let plainResponse = try await plainSession.respond(to: prompt)
            let cleanText = plainResponse.content.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleanText.isEmpty else {
                throw TrainingAssistantError.emptyResponse
            }
            return AssistantResponseDraft(
                text: cleanText,
                backendMode: .appleIntelligence,
                recommendedExercises: [],
                generatedPlan: nil
            )
        }

        let catalogNames = context.catalogExercises
            .prefix(65)
            .map(\.name)
            .joined(separator: "; ")

        let intentRule: String
        switch intent {
        case .workoutPlan:
            intentRule = "Користувач просить скласти план або шаблон тренування: заповни planTitle, planSummary і поверни 4–5 збалансованих вправ."
        case .complementSession:
            intentRule = "Користувач просить доповнити поточну сесію: порадь 2–3 додаткові вправи з каталогу, яких ще немає у сесії. НЕ створюй шаблон плану (planTitle залиш порожнім)."
        case .readinessAnalysis:
            intentRule = "Користувач просить аналіз стану/готовності: проаналізуй ЦНС, EUR та активність і запропонуй 2–3 пріоритетні вправи. НЕ створюй шаблон плану."
        case .exerciseRecommendation, .generalCoachingQuestion:
            intentRule = "Користувач просить порадити вправи: підбери 3–4 вправи з каталогу з поясненням. НЕ створюй шаблон плану."
        }

        let instructions = """
        Ти — персональний офлайн-тренер із силової та легкоатлетичної підготовки (стрибки й спринт) у iOS-застосунку Training tracker.
        Відповідай ВИКЛЮЧНО українською мовою, лаконічно, професійно та по суті.
        Обирай назви вправ ТІЛЬКИ з доступного каталогу: \(catalogNames).
        \(intentRule)
        """

        let session = LanguageModelSession(instructions: instructions)
        let response = try await session.respond(
            to: prompt,
            generating: FoundationModelAssistantPayload.self
        )
        let payload = response.content

        let cleanReply = payload.coachReply.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanReply.isEmpty else {
            throw TrainingAssistantError.emptyResponse
        }

        let normalizedQuery = WorkoutAnalytics.normalizedExerciseKey(userMessage)
        let activeSessionKeys = intent == .complementSession
            ? Set(context.currentSessionExerciseNames.map { WorkoutAnalytics.normalizedExerciseKey($0) })
            : []

        var seenKeys = activeSessionKeys
        var mappedExercises: [AssistantRecommendedExercise] = []

        for spec in payload.exercises {
            guard let item = context.catalogItem(matching: spec.exerciseName) else {
                continue
            }
            let key = WorkoutAnalytics.normalizedExerciseKey(item.name)
            guard seenKeys.insert(key).inserted else { continue }

            let clampedSets = min(6, max(2, spec.sets))
            let clampedTarget = item.measurementType.clampTargetValue(
                spec.targetValue > 0 ? spec.targetValue : item.measurementType.defaultTargetValue
            )
            let rationale = spec.rationale.trimmingCharacters(in: .whitespacesAndNewlines)

            mappedExercises.append(
                AssistantRecommendedExercise(
                    exerciseName: item.name,
                    category: item.category,
                    equipment: item.equipment,
                    measurementType: item.measurementType,
                    sets: clampedSets,
                    targetValue: clampedTarget,
                    suggestedWeightKg: context.suggestedWorkingWeight(for: item),
                    rationale: rationale.isEmpty ? "Рекомендовано локальною моделлю під ваш запит." : rationale
                )
            )
        }

        // Шаблон тренування повертаємо ВИКЛЮЧНО тоді, коли аналізатор визначив намір .workoutPlan
        if intent == .workoutPlan {
            if mappedExercises.count < 3 {
                let fallbackEngine = DeterministicTrainingAssistantEngine()
                let fallbackDraft = fallbackEngine.buildPlanResponse(
                    query: normalizedQuery,
                    equipmentFilter: DeterministicTrainingAssistantEngine.detectEquipmentFilter(in: normalizedQuery),
                    context: context,
                    overrideTitle: payload.planTitle,
                    overrideSummary: payload.planSummary
                )
                return AssistantResponseDraft(
                    text: cleanReply,
                    backendMode: .appleIntelligence,
                    recommendedExercises: [],
                    generatedPlan: fallbackDraft.generatedPlan
                )
            }

            let focus = DeterministicTrainingAssistantEngine.detectWorkoutFocus(
                in: normalizedQuery,
                context: context
            )
            let plan = AssistantWorkoutPlan(
                title: payload.planTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    ? focus.planTitle
                    : payload.planTitle,
                summary: payload.planSummary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    ? "План згенеровано локальною моделлю Apple Intelligence на пристрої."
                    : payload.planSummary,
                focus: focus,
                exercises: mappedExercises
            )

            return AssistantResponseDraft(
                text: cleanReply,
                backendMode: .appleIntelligence,
                recommendedExercises: [],
                generatedPlan: plan
            )
        }

        return AssistantResponseDraft(
            text: cleanReply,
            backendMode: .appleIntelligence,
            recommendedExercises: mappedExercises,
            generatedPlan: nil
        )
    }

    private func buildContextualPrompt(
        userMessage: String,
        intent: AssistantPromptIntent,
        context: AssistantContextSnapshot
    ) -> String {
        var lines: [String] = []
        lines.append("Класифікований намір запиту: \(intent.rawValue).")
        if let name = context.athleteName {
            lines.append("Атлет: \(name).")
        }
        if let weight = context.bodyWeightKg {
            lines.append(String(format: "Вага тіла: %.1f кг.", weight))
        }
        lines.append(
            "За останні 7 днів: силових тренувань — \(context.workoutsLast7Days), стрибків — \(context.jumpsLast7Days), спринтів — \(context.sprintsLast7Days)."
        )
        if let cns = context.cnsReadiness {
            lines.append(
                String(
                    format: "ЦНС: %@ (CMJ %.1f см, відхилення %.1f%%).",
                    cns.level.title,
                    cns.latestCMJ,
                    cns.percentDeviation
                )
            )
        }
        if let eur = context.eurSummary {
            lines.append(String(format: "EUR (CMJ/SJ): %.2f (%@).", eur.ratio, eur.level.title))
        }
        if let sprint = context.bestSprintSummary {
            lines.append("Найкращий спринт: \(sprint).")
        }
        if !context.currentSessionExerciseNames.isEmpty {
            lines.append("Вправи у поточній сесії: \(context.currentSessionExerciseNames.joined(separator: ", ")).")
        } else if !context.latestWorkoutExerciseNames.isEmpty {
            lines.append("Останнє тренування містило: \(context.latestWorkoutExerciseNames.joined(separator: ", ")).")
        }
        let undertrained = context.undertrainedCategories.prefix(2).map(\.rawValue).joined(separator: ", ")
        lines.append("Найменш навантажені категорії за 14 днів: \(undertrained).")
        lines.append("Запит користувача: \(userMessage)")
        return lines.joined(separator: "\n")
    }
    #endif
}
