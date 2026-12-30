import Foundation

/// Детермінований аналізатор наміру запиту користувача до офлайн-асистента тренувань.
/// Гарантує, що повноцінний шаблон/план тренування (`AssistantWorkoutPlan`) генерується лише тоді,
/// коли користувач явно просить скласти план, шаблон або програму тренування.
struct AssistantPromptAnalyzer {
    private init() {}

    static func classify(_ rawPrompt: String) -> AssistantPromptIntent {
        let normalized = WorkoutAnalytics.normalizedExerciseKey(rawPrompt)
        guard !normalized.isEmpty else {
            return .generalCoachingQuestion
        }

        let words = tokenizeWords(normalized)

        // 1) Спочатку перевіряємо доповнення поточної сесії, щоб «доповни поточне тренування» не трактувалось як новий шаблон
        if isComplementSessionIntent(normalized: normalized, words: words) {
            return .complementSession
        }

        // 2) Явний запит на створення плану / шаблону / програми тренування
        if isWorkoutPlanIntent(normalized: normalized, words: words) {
            return .workoutPlan
        }

        // 3) Запит на аналіз стану, готовності, сну, відновлення, ЦНС, EUR, стрибків або спринтів
        if isReadinessAnalysisIntent(normalized: normalized, words: words) {
            return .readinessAnalysis
        }

        // 4) Запит на підбір / рекомендацію окремих чи базових вправ
        if isExerciseRecommendationIntent(normalized: normalized, words: words) {
            return .exerciseRecommendation
        }

        // 5) Загальне тренерське запитання (техніка, відпочинок, привітання тощо) — без генерації шаблону
        return .generalCoachingQuestion
    }

    static func tokenizeWords(_ normalized: String) -> [String] {
        normalized
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
    }

    private static func isComplementSessionIntent(normalized: String, words: [String]) -> Bool {
        let exactPhrases = [
            "доповни",
            "доповнити",
            "що додати",
            "які вправи варто додати",
            "які вправи додати",
            "додай вправ",
            "додай до",
            "поточне тренування",
            "поточну сесі",
            "до сесі",
            "ще вправ",
            "чим закрити",
            "збалансувати поточне",
            "збалансуй сесі",
            "complement session",
            "add to session"
        ]
        if exactPhrases.contains(where: { normalized.contains($0) }) {
            return true
        }
        return words.contains(where: { $0.hasPrefix("доповн") })
    }

    private static func isWorkoutPlanIntent(normalized: String, words: [String]) -> Bool {
        // Якщо користувач запитує про існуючі шаблони або ставить питання «чи варто сьогодні тренуватись» — це НЕ генерація плану
        let questionBlockers = [
            "які шаблони",
            "скільки шаблонів",
            "чи варто",
            "чи можна",
            "як виконати",
            "як робити",
            "техніка"
        ]
        if questionBlockers.contains(where: { normalized.contains($0) }) {
            return false
        }

        // Цілі слова «план» / «плани» / «плану» (НЕ «планка» / «планки» / «планку»!)
        let planNouns: Set<String> = [
            "план", "плани", "плану",
            "шаблон", "шаблони",
            "програма", "програму", "програми",
            "спліт",
            "plan", "template", "routine", "program"
        ]
        let hasPlanNoun = words.contains { planNouns.contains($0) }

        let creationVerbs = [
            "склади", "скласт",
            "згенеруй", "згенеруват",
            "створи", "створит",
            "підготуй", "підготуват",
            "розпиши", "розписат",
            "сформуй", "сформуват",
            "побудуй",
            "дай план",
            "зроби план",
            "зроби шаблон",
            "build", "generate", "create"
        ]
        let hasCreationVerb = creationVerbs.contains { normalized.contains($0) }

        if hasPlanNoun {
            return true
        }

        if hasCreationVerb && (normalized.contains("тренуван") || normalized.contains("сесі") || normalized.contains("workout")) {
            return true
        }

        return false
    }

    private static func isReadinessAnalysisIntent(normalized: String, words: [String]) -> Bool {
        let readinessPhrases = [
            "мій стан",
            "поточний стан",
            "готовн",
            "аналіз",
            "проаналізуй",
            "цнс",
            "втом",
            "відновл",
            "сон",
            "вср",
            "пульс",
            "eur",
            "rsi",
            "мій прогрес",
            "огляд",
            "чи варто сьогодні"
        ]
        if readinessPhrases.contains(where: { normalized.contains($0) }) {
            return true
        }
        let exactWords: Set<String> = ["стан", "стану", "readiness", "recovery", "sleep"]
        return words.contains { exactWords.contains($0) }
    }

    private static func isExerciseRecommendationIntent(normalized: String, words: [String]) -> Bool {
        let exerciseTokens = [
            "базов",
            "вправ",
            "порекомендуй",
            "порадь",
            "підбери",
            "замін",
            "альтернатив",
            "чим замінити",
            "на ноги",
            "на спину",
            "на груди",
            "на плечі",
            "на кор",
            "на прес",
            "для спринту",
            "для стрибків",
            "recommend",
            "exercises"
        ]
        return exerciseTokens.contains { normalized.contains($0) }
    }
}
