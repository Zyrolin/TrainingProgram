import Foundation

struct DeterministicTrainingAssistantEngine: TrainingAssistantEngineProtocol {
    var backendMode: AssistantBackendMode { .deterministicCatalog }
    var isAvailable: Bool { true }

    private static let foundationalPriorityNames: [ExerciseCategory: [String]] = [
        .legs: [
            "Присідання зі штангою на спині",
            "Румунська станова тяга",
            "Болгарські спліт-присідання",
            "Підйом тазу зі штангою (сідничний місток)",
            "Фронтальні присідання зі штангою",
            "Нордичні згинання ніг",
            "Випади з гантелями"
        ],
        .back: [
            "Підтягування прямим хватом",
            "Тяга штанги в нахилі",
            "Класична станова тяга",
            "Тяга гантелі однією рукою в нахилі",
            "Горизонтальна тяга нижнього блоку",
            "Гіперекстензія"
        ],
        .chestAndShoulders: [
            "Жим штанги лежачи",
            "Армійський жим штанги стоячи",
            "Жим гантелей на похилій лаві",
            "Віджимання на брусах",
            "Віджимання від підлоги",
            "Розведення гантелей у нахилі"
        ],
        .explosiveAndTrack: [
            "Взяття штанги на груди",
            "Штовхання саней",
            "Вистрибування з напівприсіду",
            "Стрибки через бар'єри",
            "Швунг жимовий",
            "Кидок медболу",
            "Тяга саней у спринті"
        ],
        .armsAndCore: [
            "Планка",
            "Підйом ніг у висі",
            "Бічна планка",
            "Ролик для пресу",
            "Молоткові згинання рук з гантелями",
            "Розгинання рук на верхньому блоці"
        ]
    ]

    func respond(
        to userMessage: String,
        context: AssistantContextSnapshot
    ) async throws -> AssistantResponseDraft {
        let query = WorkoutAnalytics.normalizedExerciseKey(userMessage)
        let intent = AssistantPromptAnalyzer.classify(userMessage)
        let equipmentFilter = Self.detectEquipmentFilter(in: query)
        let categoryFilter = Self.detectCategoryFilter(in: query)

        switch intent {
        case .workoutPlan:
            return buildPlanResponse(
                query: query,
                equipmentFilter: equipmentFilter,
                context: context
            )
        case .complementSession:
            return buildSessionAdditionsResponse(
                equipmentFilter: equipmentFilter,
                categoryFilter: categoryFilter,
                context: context
            )
        case .readinessAnalysis:
            return buildReadinessResponse(
                equipmentFilter: equipmentFilter,
                context: context
            )
        case .exerciseRecommendation:
            return buildFoundationalRecommendationsResponse(
                equipmentFilter: equipmentFilter,
                categoryFilter: categoryFilter,
                context: context
            )
        case .generalCoachingQuestion:
            return buildGeneralCoachingResponse(
                query: query,
                context: context
            )
        }
    }

    // MARK: - Класифікація запиту

    static func isPlanRequest(_ rawOrNormalizedQuery: String) -> Bool {
        AssistantPromptAnalyzer.classify(rawOrNormalizedQuery) == .workoutPlan
    }

    static func isSessionAdditionRequest(_ rawOrNormalizedQuery: String) -> Bool {
        AssistantPromptAnalyzer.classify(rawOrNormalizedQuery) == .complementSession
    }

    static func isReadinessAnalysisRequest(_ rawOrNormalizedQuery: String) -> Bool {
        AssistantPromptAnalyzer.classify(rawOrNormalizedQuery) == .readinessAnalysis
    }

    static func detectWorkoutFocus(
        in normalizedQuery: String,
        context: AssistantContextSnapshot
    ) -> AssistantWorkoutFocus {
        let explosiveTokens = ["вибух", "швидк", "спринт", "стриб", "пліометр", "сфп", "реактив"]
        if explosiveTokens.contains(where: { normalizedQuery.contains($0) }) {
            return .explosiveAndSpeed
        }

        let coreRecoveryTokens = ["відновл", "розвантаж", "легк", "кор", "прес", "стабілізац"]
        if coreRecoveryTokens.contains(where: { normalizedQuery.contains($0) }) {
            return .coreAndRecovery
        }

        let legTokens = ["ног", "присід", "сідниц", "стегн", "задній ланцюг", "низ"]
        if legTokens.contains(where: { normalizedQuery.contains($0) }) {
            return .legs
        }

        let upperTokens = ["верх", "груд", "спин", "плеч", "рук", "жим"]
        if upperTokens.contains(where: { normalizedQuery.contains($0) }) {
            return .upperBody
        }

        let fullBodyTokens = ["все тіло", "усе тіло", "фулбаді", "full body", "загальн"]
        if fullBodyTokens.contains(where: { normalizedQuery.contains($0) }) {
            return .fullBody
        }

        if context.cnsReadiness?.level == .highFatigue {
            return .coreAndRecovery
        }
        if let eur = context.eurSummary {
            switch eur.level {
            case .speedDeficit:
                return .explosiveAndSpeed
            case .strengthDeficit:
                return .legs
            case .balanced:
                break
            }
        }
        return .fullBody
    }

    static func detectEquipmentFilter(in normalizedQuery: String) -> EquipmentType? {
        if normalizedQuery.contains("власн")
            || normalizedQuery.contains("без інвентар")
            || normalizedQuery.contains("без заліза")
            || normalizedQuery.contains("вдома") {
            return .bodyweight
        }
        if normalizedQuery.contains("гантел") {
            return .dumbbell
        }
        if normalizedQuery.contains("гир") {
            return .kettlebell
        }
        if normalizedQuery.contains("штанг") {
            return .barbell
        }
        if normalizedQuery.contains("тренажер") {
            return .machine
        }
        if normalizedQuery.contains("блок") || normalizedQuery.contains("кросовер") {
            return .cable
        }
        if normalizedQuery.contains("еспандер") || normalizedQuery.contains("гум") {
            return .resistanceBand
        }
        if normalizedQuery.contains("медбол") {
            return .medicineBall
        }
        if normalizedQuery.contains("сани") || normalizedQuery.contains("саней") {
            return .sled
        }
        return nil
    }

    static func detectCategoryFilter(in normalizedQuery: String) -> ExerciseCategory? {
        if normalizedQuery.contains("вибух")
            || normalizedQuery.contains("пліометр")
            || normalizedQuery.contains("сфп")
            || normalizedQuery.contains("спринт") {
            return .explosiveAndTrack
        }
        if normalizedQuery.contains("ног")
            || normalizedQuery.contains("сідниц")
            || normalizedQuery.contains("присід")
            || normalizedQuery.contains("стегн") {
            return .legs
        }
        if normalizedQuery.contains("спин")
            || normalizedQuery.contains("підтяг")
            || normalizedQuery.contains("тяг") {
            return .back
        }
        if normalizedQuery.contains("груд")
            || normalizedQuery.contains("плеч")
            || normalizedQuery.contains("жим") {
            return .chestAndShoulders
        }
        if normalizedQuery.contains("кор")
            || normalizedQuery.contains("прес")
            || normalizedQuery.contains("біцепс")
            || normalizedQuery.contains("трицепс")
            || normalizedQuery.contains("рук") {
            return .armsAndCore
        }
        return nil
    }

    // MARK: - Генерація плану / шаблону

    func buildPlanResponse(
        query: String,
        equipmentFilter: EquipmentType?,
        context: AssistantContextSnapshot,
        overrideTitle: String? = nil,
        overrideSummary: String? = nil
    ) -> AssistantResponseDraft {
        let focus = Self.detectWorkoutFocus(in: query, context: context)
        let isHighFatigue = context.cnsReadiness?.level == .highFatigue
        let isMildFatigue = context.cnsReadiness?.level == .mildFatigue

        let categorySlots: [ExerciseCategory]
        switch focus {
        case .legs:
            categorySlots = [.legs, .legs, .legs, .back, .armsAndCore]
        case .upperBody:
            categorySlots = [.chestAndShoulders, .back, .chestAndShoulders, .back, .armsAndCore]
        case .explosiveAndSpeed:
            categorySlots = isHighFatigue
                ? [.legs, .back, .armsAndCore, .armsAndCore]
                : [.explosiveAndTrack, .explosiveAndTrack, .legs, .back, .armsAndCore]
        case .fullBody:
            categorySlots = [.legs, .chestAndShoulders, .back, .legs, .armsAndCore]
        case .coreAndRecovery:
            categorySlots = [.armsAndCore, .back, .legs, .armsAndCore]
        }

        var chosenKeys = Set<String>()
        var planExercises: [AssistantRecommendedExercise] = []

        for (slotIndex, slotCategory) in categorySlots.enumerated() {
            guard let item = pickBestCatalogExercise(
                in: slotCategory,
                equipmentFilter: equipmentFilter,
                excludingKeys: chosenKeys,
                preferCustomFirst: slotIndex == 0,
                avoidHeavyAxialLoad: isHighFatigue,
                context: context
            ) else {
                continue
            }

            let key = WorkoutAnalytics.normalizedExerciseKey(item.name)
            chosenKeys.insert(key)

            let prescription = prescribeSetsAndTarget(
                for: item,
                focus: focus,
                isPrimarySlot: slotIndex < 2,
                isHighFatigue: isHighFatigue,
                isMildFatigue: isMildFatigue
            )

            let rationale = makePlanExerciseRationale(
                item: item,
                focus: focus,
                isPrimarySlot: slotIndex < 2,
                context: context
            )

            planExercises.append(
                AssistantRecommendedExercise(
                    exerciseName: item.name,
                    category: item.category,
                    equipment: item.equipment,
                    measurementType: item.measurementType,
                    sets: prescription.sets,
                    targetValue: prescription.target,
                    suggestedWeightKg: context.suggestedWorkingWeight(for: item),
                    rationale: rationale
                )
            )
        }

        let resolvedTitle = uniqueSuggestedPlanTitle(
            baseTitle: overrideTitle?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
                ? overrideTitle!
                : defaultPlanTitle(focus: focus, equipmentFilter: equipmentFilter, isHighFatigue: isHighFatigue),
            existingNames: context.existingTemplateNames
        )

        let summaryText: String
        if let overrideSummary, !overrideSummary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            summaryText = overrideSummary
        } else {
            summaryText = makePlanSummary(
                focus: focus,
                equipmentFilter: equipmentFilter,
                isHighFatigue: isHighFatigue,
                context: context
            )
        }

        let plan = AssistantWorkoutPlan(
            title: resolvedTitle,
            summary: summaryText,
            focus: focus,
            exercises: planExercises
        )

        var lines: [String] = []
        lines.append("Підготував план «\(plan.title)» (\(plan.exercises.count) вправ, усього \(plan.totalSetsCount) підходів).")
        lines.append(summaryText)
        if planExercises.contains(where: { $0.suggestedWeightKg != nil }) {
            lines.append("Робочі ваги підтягнуто з ваших попередніх записів.")
        }
        lines.append("Ви можете зберегти цей план як стандартний шаблон одним натисканням нижче.")

        return AssistantResponseDraft(
            text: lines.joined(separator: "\n\n"),
            backendMode: .deterministicCatalog,
            recommendedExercises: [],
            generatedPlan: plan
        )
    }

    // MARK: - Доповнення поточної сесії

    private func buildSessionAdditionsResponse(
        equipmentFilter: EquipmentType?,
        categoryFilter: ExerciseCategory?,
        context: AssistantContextSnapshot
    ) -> AssistantResponseDraft {
        let activeNames: [String]
        let sessionLabel: String

        if !context.currentSessionExerciseNames.isEmpty {
            activeNames = context.currentSessionExerciseNames
            sessionLabel = "поточної чернетки тренування (\(activeNames.joined(separator: ", ")))"
        } else if !context.latestWorkoutExerciseNames.isEmpty {
            activeNames = context.latestWorkoutExerciseNames
            let workoutTitle = context.latestWorkoutName ?? "останнє тренування"
            sessionLabel = "останньої сесії «\(workoutTitle)»"
        } else {
            activeNames = []
            sessionLabel = "нової сесії"
        }

        var excludedKeys = Set(activeNames.map { WorkoutAnalytics.normalizedExerciseKey($0) })
        let coveredCategories = Set(activeNames.compactMap { context.catalogItem(matching: $0)?.category })
        let isHighFatigue = context.cnsReadiness?.level == .highFatigue

        var targetCategories: [ExerciseCategory] = []
        if let categoryFilter {
            targetCategories.append(contentsOf: [categoryFilter, categoryFilter, .armsAndCore])
        } else if coveredCategories.isEmpty {
            targetCategories = [.legs, .chestAndShoulders, .back, .armsAndCore]
        } else {
            if coveredCategories.contains(.chestAndShoulders) && !coveredCategories.contains(.back) {
                targetCategories.append(.back)
            }
            if coveredCategories.contains(.back) && !coveredCategories.contains(.chestAndShoulders) {
                targetCategories.append(.chestAndShoulders)
            }
            if coveredCategories.contains(.legs) {
                targetCategories.append(.legs) // Додати антагоніст (наприклад, задній ланцюг до присідань)
            }
            if !isHighFatigue,
               !coveredCategories.contains(.explosiveAndTrack),
               (context.eurSummary?.level == .speedDeficit || context.totalSprintsCount > 0) {
                targetCategories.append(.explosiveAndTrack)
            }
            for undertrained in context.undertrainedCategories where !targetCategories.contains(undertrained) {
                if isHighFatigue && undertrained == .explosiveAndTrack { continue }
                targetCategories.append(undertrained)
            }
            if !targetCategories.contains(.armsAndCore) {
                targetCategories.append(.armsAndCore)
            }
        }

        var recommendations: [AssistantRecommendedExercise] = []
        for category in targetCategories {
            guard recommendations.count < 3 else { break }
            guard let item = pickBestCatalogExercise(
                in: category,
                equipmentFilter: equipmentFilter,
                excludingKeys: excludedKeys,
                preferCustomFirst: false,
                avoidHeavyAxialLoad: isHighFatigue,
                context: context
            ) else {
                continue
            }

            excludedKeys.insert(WorkoutAnalytics.normalizedExerciseKey(item.name))
            let sets = isHighFatigue ? 2 : 3
            let target = defaultAccessoryTarget(for: item.measurementType)
            let reason = makeAdditionRationale(
                item: item,
                coveredCategories: coveredCategories,
                isHighFatigue: isHighFatigue
            )

            recommendations.append(
                AssistantRecommendedExercise(
                    exerciseName: item.name,
                    category: item.category,
                    equipment: item.equipment,
                    measurementType: item.measurementType,
                    sets: sets,
                    targetValue: target,
                    suggestedWeightKg: context.suggestedWorkingWeight(for: item),
                    rationale: reason
                )
            )
        }

        var intro = "Проаналізував склад \(sessionLabel) і підібрав вправи для балансу м'язових груп без дублювання:"
        if isHighFatigue {
            intro += "\n\nЗ огляду на поточну втому ЦНС обсяг додаткових вправ знижено до 2 підходів без важкої ударної пліометрики."
        }

        return AssistantResponseDraft(
            text: intro,
            backendMode: .deterministicCatalog,
            recommendedExercises: recommendations,
            generatedPlan: nil
        )
    }

    // MARK: - Огляд готовності та історії

    private func buildReadinessResponse(
        equipmentFilter: EquipmentType?,
        context: AssistantContextSnapshot
    ) -> AssistantResponseDraft {
        var sections: [String] = []

        let greeting = context.athleteName.map { "\($0), ось аналіз вашого поточного стану:" }
            ?? "Ось аналіз вашого поточного стану за локальною історією:"
        sections.append(greeting)

        sections.append(
            "• Активність за 7 днів: силових тренувань — \(context.workoutsLast7Days), стрибків — \(context.jumpsLast7Days), спринтів — \(context.sprintsLast7Days) (усього в базі: \(context.totalWorkoutsCount) тренувань, \(context.totalJumpsCount) стрибків, \(context.totalSprintsCount) спринтів)."
        )

        if let cns = context.cnsReadiness {
            let sign = cns.percentDeviation >= 0 ? "+" : ""
            sections.append(
                String(
                    format: "• Готовність ЦНС: %@ (останній CMJ %.1f см проти середнього %.1f см, %@%.1f%%). %@",
                    cns.level.title,
                    cns.latestCMJ,
                    cns.baselineAverage,
                    sign,
                    cns.percentDeviation,
                    cns.level.recommendation
                )
            )
        } else {
            sections.append("• Готовність ЦНС: додайте щонайменше 2 стрибки CMJ, щоб відстежувати свіжість нервової системи.")
        }

        if let eur = context.eurSummary {
            sections.append(
                String(
                    format: "• Індекс пружності EUR (CMJ / SJ): %.2f — %@. %@",
                    eur.ratio,
                    eur.level.title,
                    eur.level.recommendation
                )
            )
        }

        if let bestRSI = context.bestDropJumpRSI {
            sections.append(String(format: "• Найкращий реактивний індекс (RSI у Drop Jump): %.2f.", bestRSI))
        }

        if let sprintSummary = context.bestSprintSummary {
            sections.append("• Орієнтир у спринті (PR): \(sprintSummary).")
        }

        let priorityCategory: ExerciseCategory
        if context.cnsReadiness?.level == .highFatigue {
            priorityCategory = .armsAndCore
        } else if context.eurSummary?.level == .speedDeficit {
            priorityCategory = .explosiveAndTrack
        } else if context.eurSummary?.level == .strengthDeficit {
            priorityCategory = .legs
        } else {
            priorityCategory = context.undertrainedCategories.first ?? .legs
        }

        let suggestions = selectFoundationalExercises(
            preferredCategories: [priorityCategory, context.undertrainedCategories.dropFirst().first ?? .back],
            equipmentFilter: equipmentFilter,
            limit: 3,
            context: context
        )

        sections.append("Рекомендований акцент на найближчу сесію — «\(priorityCategory.rawValue)»:")

        return AssistantResponseDraft(
            text: sections.joined(separator: "\n\n"),
            backendMode: .deterministicCatalog,
            recommendedExercises: suggestions,
            generatedPlan: nil
        )
    }

    // MARK: - Рекомендації базових вправ

    private func buildFoundationalRecommendationsResponse(
        equipmentFilter: EquipmentType?,
        categoryFilter: ExerciseCategory?,
        context: AssistantContextSnapshot
    ) -> AssistantResponseDraft {
        let categories: [ExerciseCategory]
        if let categoryFilter {
            categories = [categoryFilter, categoryFilter, categoryFilter, .armsAndCore]
        } else {
            let undertrained = context.undertrainedCategories
            categories = Array(undertrained.prefix(4))
        }

        let exercises = selectFoundationalExercises(
            preferredCategories: categories,
            equipmentFilter: equipmentFilter,
            limit: 4,
            context: context
        )

        var headerParts: [String] = []
        if let categoryFilter {
            headerParts.append("Підібрав базові вправи у категорії «\(categoryFilter.rawValue)»")
        } else {
            let focusNames = Array(context.undertrainedCategories.prefix(2)).map(\.shortName).joined(separator: " та ")
            headerParts.append("Підібрав фундаментальні багатосуглобові вправи з акцентом на найменш навантажені за 14 днів групи (\(focusNames))")
        }
        if let equipmentFilter {
            headerParts.append("під обладнання «\(equipmentFilter.shortName)»")
        }

        var message = headerParts.joined(separator: " ") + "."
        if context.eurSummary?.level == .speedDeficit {
            message += " За вашим індексом EUR варто поєднувати базову силу зі швидкісно-силовою роботою."
        } else if context.eurSummary?.level == .strengthDeficit {
            message += " За вашим індексом EUR пріоритет максимальної сили дасть найбільший приріст у стрибках і старті."
        }

        return AssistantResponseDraft(
            text: message,
            backendMode: .deterministicCatalog,
            recommendedExercises: exercises,
            generatedPlan: nil
        )
    }

    // MARK: - Загальні тренерські запитання (без генерації шаблону)

    private func buildGeneralCoachingResponse(
        query: String,
        context: AssistantContextSnapshot
    ) -> AssistantResponseDraft {
        if query.contains("відпочин") || query.contains("пауз") || query.contains("між підход") {
            return AssistantResponseDraft(
                text: "Орієнтири відпочинку між робочими підходами:\n\n• Максимальна сила та вибухова робота / спринти (1–5 повт.): 3–5 хв для повного відновлення КрФ та ЦНС.\n• Базова гіпертрофія та сила (6–10 повт.): 2–3 хв.\n• Допоміжні вправи та кор (10–15 повт. або утримання): 60–90 с.",
                backendMode: .deterministicCatalog,
                recommendedExercises: [],
                generatedPlan: nil
            )
        }

        if query.contains("планк") || query.contains("технік") {
            if let matchedItem = context.catalogItem(matching: query) {
                let weightNote = context.suggestedWorkingWeight(for: matchedItem)
                    .map { " Остання зафіксована робоча вага у вашій історії: \(WorkoutDraftExercise.formatWeight($0)) кг." } ?? ""
                return AssistantResponseDraft(
                    text: "Вправа «\(matchedItem.name)» належить до категорії «\(matchedItem.category.rawValue)» (обладнання: \(matchedItem.equipment.rawValue), облік: \(matchedItem.measurementType.rawValue)). Контролюйте стабільне положення корпусу, повну амплітуду без ривків та рівномірне дихання.\(weightNote)",
                    backendMode: .deterministicCatalog,
                    recommendedExercises: [],
                    generatedPlan: nil
                )
            }
            return AssistantResponseDraft(
                text: "Для якісної техніки тримайте нейтральне положення хребта, напружуйте прес і сідниці та уникайте втрати швидкості або форми в останніх повторах (залишайте 1–2 повтори в запасі, RIR 1–2).",
                backendMode: .deterministicCatalog,
                recommendedExercises: [],
                generatedPlan: nil
            )
        }

        if query.contains("шаблон") {
            let namesText = context.existingTemplateNames.isEmpty
                ? "У вас поки немає збережених шаблонів."
                : "Ваші збережені шаблони (\(context.existingTemplateNames.count)): \(context.existingTemplateNames.joined(separator: ", "))."
            return AssistantResponseDraft(
                text: "\(namesText)\n\nЯкщо хочете створити новий — напишіть, наприклад: «Склади план тренування на ноги» або «Створи шаблон на верх тіла».",
                backendMode: .deterministicCatalog,
                recommendedExercises: [],
                generatedPlan: nil
            )
        }

        let namePrefix = context.athleteName.map { "\($0), чим" } ?? "Чим"
        let text = """
        \(namePrefix) можу допомогти? Ось що я вмію офлайн:
        • Проаналізувати готовність за тренуваннями, стрибками (ЦНС, EUR, RSI) і спринтами — запитайте «Проаналізуй мій стан».
        • Підібрати базові вправи або заміну під ваш інвентар — «Порадь вправи на спину» чи «Базові вправи з гантелями».
        • Доповнити поточну сесію — «Доповни поточне тренування».
        • Скласти готовий шаблон лише тоді, коли він потрібен — «Склади план на ноги».
        """
        return AssistantResponseDraft(
            text: text,
            backendMode: .deterministicCatalog,
            recommendedExercises: [],
            generatedPlan: nil
        )
    }

    // MARK: - Допоміжний вибір вправ із ExerciseCatalog

    private func selectFoundationalExercises(
        preferredCategories: [ExerciseCategory],
        equipmentFilter: EquipmentType?,
        limit: Int,
        context: AssistantContextSnapshot
    ) -> [AssistantRecommendedExercise] {
        let isHighFatigue = context.cnsReadiness?.level == .highFatigue
        var excludedKeys = Set(context.currentSessionExerciseNames.map { WorkoutAnalytics.normalizedExerciseKey($0) })
        var result: [AssistantRecommendedExercise] = []

        for category in preferredCategories {
            guard result.count < limit else { break }
            guard let item = pickBestCatalogExercise(
                in: category,
                equipmentFilter: equipmentFilter,
                excludingKeys: excludedKeys,
                preferCustomFirst: true,
                avoidHeavyAxialLoad: isHighFatigue,
                context: context
            ) else {
                continue
            }

            excludedKeys.insert(WorkoutAnalytics.normalizedExerciseKey(item.name))
            let sets = isHighFatigue ? 3 : 4
            let target = defaultFoundationalTarget(for: item)
            let count14d = context.categoryCountsLast14Days[item.category, default: 0]
            let rationale: String
            if item.isCustom {
                rationale = "Ваша власна вправа з каталогу («\(item.category.shortName)»); виконань категорії за 14 днів: \(count14d)."
            } else if count14d == 0 {
                rationale = "Базовий рух категорії «\(item.category.shortName)», яку ви не тренували останні 14 днів."
            } else {
                rationale = "Фундаментальна вправа категорії «\(item.category.shortName)» для розвитку сили та переносу в рух."
            }

            result.append(
                AssistantRecommendedExercise(
                    exerciseName: item.name,
                    category: item.category,
                    equipment: item.equipment,
                    measurementType: item.measurementType,
                    sets: sets,
                    targetValue: target,
                    suggestedWeightKg: context.suggestedWorkingWeight(for: item),
                    rationale: rationale
                )
            )
        }

        if result.count < limit {
            for fallbackCategory in ExerciseCategory.allCases where result.count < limit {
                guard let item = pickBestCatalogExercise(
                    in: fallbackCategory,
                    equipmentFilter: equipmentFilter,
                    excludingKeys: excludedKeys,
                    preferCustomFirst: false,
                    avoidHeavyAxialLoad: isHighFatigue,
                    context: context
                ) else {
                    continue
                }
                excludedKeys.insert(WorkoutAnalytics.normalizedExerciseKey(item.name))
                result.append(
                    AssistantRecommendedExercise(
                        exerciseName: item.name,
                        category: item.category,
                        equipment: item.equipment,
                        measurementType: item.measurementType,
                        sets: isHighFatigue ? 3 : 3,
                        targetValue: defaultFoundationalTarget(for: item),
                        suggestedWeightKg: context.suggestedWorkingWeight(for: item),
                        rationale: "Базова вправа категорії «\(item.category.shortName)»."
                    )
                )
            }
        }

        return result
    }

    private func pickBestCatalogExercise(
        in category: ExerciseCategory,
        equipmentFilter: EquipmentType?,
        excludingKeys: Set<String>,
        preferCustomFirst: Bool,
        avoidHeavyAxialLoad: Bool,
        context: AssistantContextSnapshot
    ) -> CatalogExerciseItem? {
        let heavyAxialKeys: Set<String> = avoidHeavyAxialLoad ? [
            WorkoutAnalytics.normalizedExerciseKey("Класична станова тяга"),
            WorkoutAnalytics.normalizedExerciseKey("Станова тяга сумо"),
            WorkoutAnalytics.normalizedExerciseKey("Присідання зі штангою на спині"),
            WorkoutAnalytics.normalizedExerciseKey("Взяття штанги на груди"),
            WorkoutAnalytics.normalizedExerciseKey("Ривок штанги з вису"),
            WorkoutAnalytics.normalizedExerciseKey("Стрибки через бар'єри")
        ] : []

        let candidates = context.catalogExercises.filter { item in
            guard item.category == category else { return false }
            if let equipmentFilter, item.equipment != equipmentFilter {
                return false
            }
            let key = WorkoutAnalytics.normalizedExerciseKey(item.name)
            guard !key.isEmpty, !excludingKeys.contains(key) else { return false }
            if heavyAxialKeys.contains(key) {
                return false
            }
            return true
        }

        guard !candidates.isEmpty else {
            if equipmentFilter != nil {
                return nil
            }
            return context.catalogExercises.first { item in
                item.category == category && !excludingKeys.contains(WorkoutAnalytics.normalizedExerciseKey(item.name))
            }
        }

        if preferCustomFirst,
           let customCandidate = candidates.first(where: {
               $0.isCustom && !context.recentExerciseKeysLast7Days.contains(WorkoutAnalytics.normalizedExerciseKey($0.name))
           }) {
            return customCandidate
        }

        let priorityList = Self.foundationalPriorityNames[category] ?? []
        let freshPriority = priorityList.compactMap { priorityName -> CatalogExerciseItem? in
            let pKey = WorkoutAnalytics.normalizedExerciseKey(priorityName)
            guard !context.recentExerciseKeysLast7Days.contains(pKey) else { return nil }
            return candidates.first { WorkoutAnalytics.normalizedExerciseKey($0.name) == pKey }
        }
        if let topFresh = freshPriority.first {
            return topFresh
        }

        for priorityName in priorityList {
            let pKey = WorkoutAnalytics.normalizedExerciseKey(priorityName)
            if let match = candidates.first(where: { WorkoutAnalytics.normalizedExerciseKey($0.name) == pKey }) {
                return match
            }
        }

        if let freshAny = candidates.first(where: {
            !context.recentExerciseKeysLast7Days.contains(WorkoutAnalytics.normalizedExerciseKey($0.name))
        }) {
            return freshAny
        }

        return candidates.first
    }

    private func prescribeSetsAndTarget(
        for item: CatalogExerciseItem,
        focus: AssistantWorkoutFocus,
        isPrimarySlot: Bool,
        isHighFatigue: Bool,
        isMildFatigue: Bool
    ) -> (sets: Int, target: Int) {
        let baseSets: Int
        if isHighFatigue {
            baseSets = 2
        } else if isMildFatigue {
            baseSets = 3
        } else {
            baseSets = isPrimarySlot ? 4 : 3
        }

        let target: Int
        switch item.measurementType {
        case .weightAndReps:
            switch focus {
            case .explosiveAndSpeed:
                target = item.category == .explosiveAndTrack ? 4 : 5
            case .legs, .upperBody, .fullBody:
                target = isPrimarySlot ? 5 : 8
            case .coreAndRecovery:
                target = 10
            }
        case .repsOnly:
            target = item.category == .explosiveAndTrack ? 6 : 10
        case .durationSeconds:
            target = isHighFatigue ? 35 : 45
        case .weightAndDuration:
            target = 30
        case .distanceMeters, .weightAndDistance:
            target = focus == .explosiveAndSpeed ? 20 : 25
        }

        return (baseSets, item.measurementType.clampTargetValue(target))
    }

    private func defaultFoundationalTarget(for item: CatalogExerciseItem) -> Int {
        switch item.measurementType {
        case .weightAndReps:
            return item.category == .explosiveAndTrack ? 4 : 6
        case .repsOnly:
            return item.category == .explosiveAndTrack ? 6 : 10
        case .durationSeconds:
            return 45
        case .weightAndDuration:
            return 30
        case .distanceMeters, .weightAndDistance:
            return 20
        }
    }

    private func defaultAccessoryTarget(for measurementType: ExerciseMeasurementType) -> Int {
        switch measurementType {
        case .weightAndReps:
            return 8
        case .repsOnly:
            return 12
        case .durationSeconds:
            return 45
        case .weightAndDuration:
            return 30
        case .distanceMeters, .weightAndDistance:
            return 20
        }
    }

    private func defaultPlanTitle(
        focus: AssistantWorkoutFocus,
        equipmentFilter: EquipmentType?,
        isHighFatigue: Bool
    ) -> String {
        var title = isHighFatigue && focus == .coreAndRecovery
            ? "Розвантажувальне тренування та кор"
            : focus.planTitle
        if let equipmentFilter {
            title += " (\(equipmentFilter.shortName))"
        }
        return title
    }

    private func uniqueSuggestedPlanTitle(
        baseTitle: String,
        existingNames: [String]
    ) -> String {
        let existingKeys = Set(existingNames.map { WorkoutAnalytics.normalizedExerciseKey($0) })
        if !existingKeys.contains(WorkoutAnalytics.normalizedExerciseKey(baseTitle)) {
            return baseTitle
        }
        var suffix = 2
        while existingKeys.contains(WorkoutAnalytics.normalizedExerciseKey("\(baseTitle) \(suffix)")) {
            suffix += 1
        }
        return "\(baseTitle) \(suffix)"
    }

    private func makePlanSummary(
        focus: AssistantWorkoutFocus,
        equipmentFilter: EquipmentType?,
        isHighFatigue: Bool,
        context: AssistantContextSnapshot
    ) -> String {
        var parts: [String] = []
        switch focus {
        case .legs:
            parts.append("Акцент на базову силу квадрицепсів, сідниць та задньої поверхні стегна зі стабілізацією кора.")
        case .upperBody:
            parts.append("Збалансоване поєднання жимових і тягових рухів для симетричного розвитку верху тіла.")
        case .explosiveAndSpeed:
            parts.append("Розвиток потужності, швидкості наростання зусилля (RFD) та прискорення для спринтів і стрибків.")
        case .fullBody:
            parts.append("Універсальна базова сесія на основні рухові патерни: присід, жим, тяга та стабільність кора.")
        case .coreAndRecovery:
            parts.append("Контрольована робота над стабільністю кора, поставою та м'язовим балансом без перевантаження ЦНС.")
        }

        if let equipmentFilter {
            parts.append("Вправи відфільтровано під інвентар: «\(equipmentFilter.rawValue)».")
        }

        if isHighFatigue {
            parts.append("Обсяг знижено з урахуванням спаду CMJ для безпечного відновлення ЦНС.")
        } else if let eur = context.eurSummary {
            switch eur.level {
            case .speedDeficit where focus == .explosiveAndSpeed:
                parts.append("Підібрано під ваш профіль EUR (< 1.05) для підвищення реактивності.")
            case .strengthDeficit where focus == .legs || focus == .fullBody:
                parts.append("Підібрано під ваш профіль EUR (> 1.15) для підняття силового фундаменту.")
            default:
                break
            }
        }

        return parts.joined(separator: " ")
    }

    private func makePlanExerciseRationale(
        item: CatalogExerciseItem,
        focus: AssistantWorkoutFocus,
        isPrimarySlot: Bool,
        context: AssistantContextSnapshot
    ) -> String {
        if isPrimarySlot {
            switch focus {
            case .explosiveAndSpeed:
                return "Ключовий швидкісно-силовий рух для переносу потужності у стартовий розгін і стрибок."
            case .legs:
                return "Головна багатосуглобова вправа сесії для розвитку максимальної сили ніг."
            case .upperBody:
                return "Базовий силовий рух для прогресії робочих ваг верху тіла."
            case .fullBody:
                return "Фундаментальна вправа категорії «\(item.category.shortName)»."
            case .coreAndRecovery:
                return "Контрольована стабілізаційна робота без зайвого осьового навантаження."
            }
        }

        if item.category == .armsAndCore {
            return "Зміцнює кор для жорсткої передачі зусилля між низом і верхом тіла."
        }
        if context.categoryCountsLast14Days[item.category, default: 0] == 0 {
            return "Закриває групу «\(item.category.shortName)», яка була без навантаження останні 14 днів."
        }
        return "Допоміжна вправа («\(item.equipment.shortName)») для збалансованого обсягу сесії."
    }

    private func makeAdditionRationale(
        item: CatalogExerciseItem,
        coveredCategories: Set<ExerciseCategory>,
        isHighFatigue: Bool
    ) -> String {
        if isHighFatigue {
            return "Помірне доповнення категорії «\(item.category.shortName)» без перевантаження ЦНС."
        }
        if item.category == .back && coveredCategories.contains(.chestAndShoulders) {
            return "Тяговий антагоніст для балансу плечового поясу після жимових вправ."
        }
        if item.category == .chestAndShoulders && coveredCategories.contains(.back) {
            return "Жимовий рух для симетрії верху тіла разом із тягами спини."
        }
        if item.category == .armsAndCore {
            return "Завершальна стабілізація кора для підтримки техніки та захисту попереку."
        }
        if item.category == .explosiveAndTrack {
            return "Додає швидкісно-силовий стимул для покращення реактивності та спринту."
        }
        return "Доповнює тренування роботою на «\(item.category.shortName)»."
    }
}
