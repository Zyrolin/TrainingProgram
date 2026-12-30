import Foundation
import SwiftData
import Testing
@testable import Training_tracker

@MainActor
struct TrainingAssistantTests {

    private func makeInMemoryContainer() throws -> ModelContainer {
        let schema = Schema([
            WorkoutRecord.self,
            Exercise.self,
            JumpRecord.self,
            Template.self,
            SprintRecord.self,
            AthleteProfile.self,
            CustomExercise.self
        ])
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: true,
            cloudKitDatabase: .none
        )
        return try ModelContainer(for: schema, configurations: [configuration])
    }

    @Test func contextSnapshotAggregatesWorkoutsJumpsSprintsAndCustomExercises() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext
        let now = Date()
        let day: TimeInterval = 86_400

        let profile = AthleteProfile(name: "Петро", heightCm: 184, bodyWeightKg: 81.5)
        context.insert(profile)

        let custom = try #require(
            ExerciseCatalog.addCustomExercise(
                name: "Вистрибування з гирею",
                category: .explosiveAndTrack,
                equipment: .kettlebell,
                measurementType: .weightAndReps,
                existingCustomExercises: [],
                in: context
            )
        )

        let workout = WorkoutRecord(
            exercises: [
                Exercise(
                    exerciseName: "Присідання зі штангою на спині",
                    weight: 125,
                    sets: 4,
                    reps: 5,
                    setWeights: [120, 125, 125, 125],
                    setReps: [5, 5, 5, 5],
                    equipment: .barbell,
                    measurementType: .weightAndReps
                ),
                Exercise(
                    exerciseName: "Жим штанги лежачи",
                    weight: 95,
                    sets: 4,
                    reps: 6,
                    equipment: .barbell,
                    measurementType: .weightAndReps
                )
            ],
            date: now.addingTimeInterval(-2 * day),
            name: "Базова сила"
        )
        context.insert(workout)

        let cmjBaseline1 = JumpRecord(date: now.addingTimeInterval(-10 * day), height: 50.0, type: .contermovementJump)
        let cmjBaseline2 = JumpRecord(date: now.addingTimeInterval(-5 * day), height: 51.0, type: .contermovementJump)
        let cmjLatest = JumpRecord(date: now.addingTimeInterval(-1 * day), height: 53.0, type: .contermovementJump)
        let sj = JumpRecord(date: now.addingTimeInterval(-1 * day), height: 51.5, type: .squatJump)
        let dj = JumpRecord(
            date: now.addingTimeInterval(-1 * day),
            height: 44.0,
            type: .dropJump,
            flightTime: 0.60,
            contactTime: 0.18
        )
        for jump in [cmjBaseline1, cmjBaseline2, cmjLatest, sj, dj] {
            context.insert(jump)
        }

        let sprint = SprintRecord(
            date: now.addingTimeInterval(-1 * day),
            distance: 30,
            time: 4.12,
            splits: [1.80, 2.98],
            splitDistances: [10, 20]
        )
        context.insert(sprint)
        try context.save()

        let snapshot = AssistantContextSnapshot.build(
            workouts: [workout],
            jumps: [cmjBaseline1, cmjBaseline2, cmjLatest, sj, dj],
            sprints: [sprint],
            templates: [],
            customExercises: [custom],
            profile: profile,
            currentDraftExercises: [
                WorkoutDraftExercise(name: "Жим штанги лежачи", weightInput: "95", sets: 4, reps: 5)
            ],
            now: now
        )

        #expect(snapshot.athleteName == "Петро")
        #expect(snapshot.bodyWeightKg == 81.5)
        #expect(snapshot.workoutsLast7Days == 1)
        #expect(snapshot.jumpsLast7Days == 4)
        #expect(snapshot.sprintsLast7Days == 1)
        #expect(snapshot.cnsReadiness?.level == .optimal)
        // EUR = 53.0 / 51.5 ≈ 1.029 (< 1.05 -> speedDeficit)
        #expect(snapshot.eurSummary?.level == .speedDeficit)
        #expect(snapshot.bestDropJumpRSI != nil)
        #expect(snapshot.bestSprintSummary?.contains("30 м") == true)
        #expect(snapshot.currentSessionExerciseNames == ["Жим штанги лежачи"])
        #expect(snapshot.catalogItem(matching: "Вистрибування з гирею")?.isCustom == true)

        let squatItem = try #require(snapshot.catalogItem(matching: "Присідання зі штангою на спині"))
        #expect(snapshot.suggestedWorkingWeight(for: squatItem) == 125.0)
        // Спина, вибухова сила та кор не тренувались за 14 днів -> на початку списку undertrainedCategories
        #expect(snapshot.undertrainedCategories.prefix(3).contains(.back))
    }

    @Test func deterministicAssistantRecommendsFoundationalExercisesAndFiltersByEquipment() async throws {
        let now = Date()
        let legsOnlyWorkout = WorkoutRecord(
            exercises: [
                Exercise(exerciseName: "Присідання зі штангою на спині", weight: 110, sets: 4, reps: 5),
                Exercise(exerciseName: "Румунська станова тяга", weight: 100, sets: 3, reps: 8)
            ],
            date: now.addingTimeInterval(-86_400),
            name: "Ноги"
        )

        let snapshot = AssistantContextSnapshot.build(
            workouts: [legsOnlyWorkout],
            jumps: [],
            sprints: [],
            now: now
        )

        let service = TrainingAssistantService(
            primaryEngine: nil,
            fallbackEngine: DeterministicTrainingAssistantEngine(),
            includeWelcomeMessage: false
        )

        let foundationalReply = try #require(
            await service.sendMessage(
                AssistantQuickPrompt.foundationalExercises.promptText,
                context: snapshot
            )
        )
        #expect(foundationalReply.backendMode == .deterministicCatalog)
        #expect(foundationalReply.recommendedExercises.count >= 3)
        // Не повинно складатися лише з ніг, бо спина/груди/кор/вибух не тренувалися
        #expect(foundationalReply.recommendedExercises.contains { $0.category != .legs })

        let bodyweightReply = try #require(
            await service.sendMessage(
                "Порекомендуй базові вправи з власною вагою вдома",
                context: snapshot
            )
        )
        #expect(!bodyweightReply.recommendedExercises.isEmpty)
        #expect(bodyweightReply.recommendedExercises.allSatisfy { $0.equipment == .bodyweight })
    }

    @Test func sessionAdditionSuggestionsComplementActiveDraftAndRespectHighCNSFatigue() async throws {
        let now = Date()
        let day: TimeInterval = 86_400

        // Імітуємо сильну втому ЦНС: середній CMJ = 52 см, останній = 45 см (-13.5%)
        let jumps = [
            JumpRecord(date: now.addingTimeInterval(-9 * day), height: 52.0, type: .contermovementJump),
            JumpRecord(date: now.addingTimeInterval(-5 * day), height: 52.0, type: .contermovementJump),
            JumpRecord(date: now.addingTimeInterval(-1 * day), height: 45.0, type: .contermovementJump)
        ]

        let currentDrafts = [
            WorkoutDraftExercise(name: "Жим штанги лежачи", weightInput: "90", sets: 4, reps: 6),
            WorkoutDraftExercise(name: "Армійський жим штанги стоячи", weightInput: "55", sets: 3, reps: 8)
        ]

        let snapshot = AssistantContextSnapshot.build(
            workouts: [],
            jumps: jumps,
            sprints: [SprintRecord(date: now, distance: 60, time: 7.45)],
            currentDraftExercises: currentDrafts,
            now: now
        )
        #expect(snapshot.cnsReadiness?.level == .highFatigue)

        let engine = DeterministicTrainingAssistantEngine()
        let draft = try await engine.respond(
            to: AssistantQuickPrompt.complementSession.promptText,
            context: snapshot
        )

        #expect(draft.generatedPlan == nil)
        #expect(draft.recommendedExercises.count == 3)
        // Жодна вже додана в сесію вправа не дублюється
        let suggestedNames = Set(draft.recommendedExercises.map(\.exerciseName))
        #expect(!suggestedNames.contains("Жим штанги лежачи"))
        #expect(!suggestedNames.contains("Армійський жим штанги стоячи"))
        // Оскільки в сесії лише жими, першим доповненням має бути тяговий антагоніст для спини
        #expect(draft.recommendedExercises.contains { $0.category == .back })
        // За високої втоми ЦНС кількість підходів зменшена до 2 і немає важкої ударної пліометрики
        #expect(draft.recommendedExercises.allSatisfy { $0.sets == 2 })
        #expect(!draft.recommendedExercises.contains { $0.category == .explosiveAndTrack })
    }

    @Test func generatedPlanSavesAsStandardTemplateWithHistoryPrefillAndSafeCloning() async throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext
        let now = Date()

        // Історія з виконаними присіданнями 130 кг та існуючим шаблоном для перевірки унікальності назви
        let pastWorkout = WorkoutRecord(
            exercises: [
                Exercise(
                    exerciseName: "Присідання зі штангою на спині",
                    weight: 130,
                    sets: 4,
                    reps: 5,
                    setWeights: [130, 130, 130, 130],
                    setReps: [5, 5, 5, 5],
                    equipment: .barbell,
                    measurementType: .weightAndReps
                )
            ],
            date: now.addingTimeInterval(-10 * 86_400),
            name: "Минулі ноги"
        )
        let existingTemplate = Template(
            name: AssistantWorkoutFocus.legs.planTitle,
            exercises: []
        )
        context.insert(pastWorkout)
        context.insert(existingTemplate)
        try context.save()

        let snapshot = AssistantContextSnapshot.build(
            workouts: [pastWorkout],
            jumps: [],
            sprints: [],
            templates: [existingTemplate],
            now: now
        )

        let service = TrainingAssistantService(
            primaryEngine: nil,
            fallbackEngine: DeterministicTrainingAssistantEngine()
        )

        let planMessage = try #require(
            await service.sendMessage(
                AssistantQuickPrompt.legsPlan.promptText,
                context: snapshot
            )
        )
        let plan = try #require(planMessage.generatedPlan)
        #expect(plan.focus == .legs)
        #expect(plan.exercises.count >= 4)
        // Оскільки шаблон «Сила ніг та заднього ланцюга» вже існує, пропонується унікальна назва з суфіксом «2»
        #expect(plan.title == "\(AssistantWorkoutFocus.legs.planTitle) 2")
        #expect(plan.exercises.first(where: { $0.exerciseName == "Присідання зі штангою на спині" })?.suggestedWeightKg == 130.0)

        let savedTemplate = try #require(
            service.savePlanAsTemplate(
                plan,
                customName: "Мій офлайн-план ніг",
                history: [pastWorkout],
                forMessageID: planMessage.id,
                in: context
            )
        )

        #expect(savedTemplate.name == "Мій офлайн-план ніг")
        #expect(savedTemplate.execrcises.count == plan.exercises.count)
        #expect(service.messages.last?.savedTemplateName == "Мій офлайн-план ніг")

        let persistedTemplates = try context.fetch(FetchDescriptor<Template>())
        #expect(persistedTemplates.contains { $0.name == "Мій офлайн-план ніг" })

        let templateSquat = try #require(
            savedTemplate.execrcises.first(where: { $0.exerciseName == "Присідання зі штангою на спині" })
        )
        #expect(templateSquat.weight == 130.0)
        #expect(templateSquat.resolvedEquipment == .barbell)
        #expect(templateSquat.resolvedMeasurementType == .weightAndReps)

        // Створення тренування з цього шаблону клонує Exercise і не ламає шаблон після видалення тренування
        let workoutDrafts = WorkoutDraftExercise.from(template: savedTemplate, history: [pastWorkout])
        let createdWorkout = try #require(
            WorkoutAnalytics.createWorkout(
                name: savedTemplate.name,
                drafts: workoutDrafts,
                in: context
            )
        )
        context.delete(createdWorkout)
        try context.save()

        #expect(savedTemplate.execrcises.count == plan.exercises.count)
    }

    @Test func serviceUsesPrimaryOnDeviceEngineWhenAvailableAndFallsBackDeterministicallyOnError() async throws {
        let snapshot = AssistantContextSnapshot.build(
            workouts: [],
            jumps: [
                JumpRecord(height: 54.0, type: .contermovementJump),
                JumpRecord(height: 46.0, type: .squatJump)
            ],
            sprints: []
        )

        // 1) Доступний первинний рушій Apple Intelligence використовується пріоритетно
        let mockAppleEngine = MockAssistantEngine(
            backendMode: .appleIntelligence,
            isAvailable: true,
            shouldThrow: false
        )
        let primaryService = TrainingAssistantService(
            primaryEngine: mockAppleEngine,
            fallbackEngine: DeterministicTrainingAssistantEngine(),
            includeWelcomeMessage: true
        )
        #expect(primaryService.activeBackendMode == .appleIntelligence)

        let appleReply = try #require(
            await primaryService.sendMessage("Проаналізуй мій стан", context: snapshot)
        )
        #expect(appleReply.backendMode == .appleIntelligence)
        #expect(appleReply.text.contains("Локальна модель"))

        // 2) Якщо первинний рушій кидає помилку, сервіс прозоро переходить на детермінований офлайн-рушій
        let failingEngine = MockAssistantEngine(
            backendMode: .appleIntelligence,
            isAvailable: true,
            shouldThrow: true
        )
        let fallbackService = TrainingAssistantService(
            primaryEngine: failingEngine,
            fallbackEngine: DeterministicTrainingAssistantEngine(),
            includeWelcomeMessage: false
        )

        let fallbackReply = try #require(
            await fallbackService.sendMessage(
                AssistantQuickPrompt.readinessOverview.promptText,
                context: snapshot
            )
        )
        #expect(fallbackReply.backendMode == .deterministicCatalog)
        // EUR = 54 / 46 = 1.17 (> 1.15 -> strengthDeficit) має відобразитись у відповіді
        #expect(fallbackReply.text.contains("EUR"))
        #expect(!fallbackReply.recommendedExercises.isEmpty)
    }

    @Test func promptAnalyzerClassifiesIntentsAndPreventsUnwantedTemplateGeneration() async throws {
        // Явні запити на план / шаблон
        #expect(AssistantPromptAnalyzer.classify("Склади план тренування на ноги") == .workoutPlan)
        #expect(AssistantPromptAnalyzer.classify("Згенеруй шаблон на верх тіла") == .workoutPlan)
        #expect(AssistantPromptAnalyzer.classify("Програма тренувань на все тіло") == .workoutPlan)

        // Запити, які НЕ повинні помилково створювати шаблон (зокрема «планка», «які шаблони», «чи варто»)
        #expect(AssistantPromptAnalyzer.classify("Як правильно робити планку?") == .generalCoachingQuestion)
        #expect(AssistantPromptAnalyzer.classify("Які шаблони у мене є?") == .generalCoachingQuestion)
        #expect(AssistantPromptAnalyzer.classify("Скільки відпочивати між підходами?") == .generalCoachingQuestion)
        #expect(AssistantPromptAnalyzer.classify("Привіт!") == .generalCoachingQuestion)
        #expect(AssistantPromptAnalyzer.classify("Чи варто сьогодні тренуватися?") == .readinessAnalysis)
        #expect(AssistantPromptAnalyzer.classify("Порадь базові вправи на спину") == .exerciseRecommendation)
        #expect(AssistantPromptAnalyzer.classify("Доповни поточне тренування") == .complementSession)

        let existingTemplate = Template(name: "Сила ніг", exercises: [])
        let snapshot = AssistantContextSnapshot.build(
            workouts: [],
            jumps: [],
            sprints: [],
            templates: [existingTemplate]
        )
        let service = TrainingAssistantService(
            primaryEngine: nil,
            fallbackEngine: DeterministicTrainingAssistantEngine(),
            includeWelcomeMessage: false
        )

        for nonPlanPrompt in [
            "Привіт!",
            "Як правильно робити планку?",
            "Які шаблони у мене є?",
            "Скільки відпочивати між підходами?",
            "Проаналізуй мій стан",
            "Порадь вправи на спину",
            "Доповни поточне тренування"
        ] {
            let reply = try #require(await service.sendMessage(nonPlanPrompt, context: snapshot))
            #expect(reply.generatedPlan == nil)
        }

        let explicitPlanReply = try #require(
            await service.sendMessage("Склади план тренування на верх тіла", context: snapshot)
        )
        #expect(explicitPlanReply.generatedPlan != nil)
    }
}

private struct MockAssistantEngine: TrainingAssistantEngineProtocol {
    let backendMode: AssistantBackendMode
    let isAvailable: Bool
    let shouldThrow: Bool

    func respond(
        to userMessage: String,
        context: AssistantContextSnapshot
    ) async throws -> AssistantResponseDraft {
        if shouldThrow {
            throw TrainingAssistantError.modelUnavailable
        }
        return AssistantResponseDraft(
            text: "Локальна модель обробила запит: \(userMessage)",
            backendMode: backendMode
        )
    }
}
