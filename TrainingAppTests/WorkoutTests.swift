import Foundation
import SwiftData
import Testing
@testable import Training_tracker

@MainActor
struct WorkoutTests {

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

    @Test func draftExercisesSupportMultipleCustomExercisesCommaWeightsAndValidation() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext

        let bench = WorkoutDraftExercise(name: " Жим лежачи ", weightInput: "82,5", sets: 4, reps: 6)
        let row = WorkoutDraftExercise(name: "Тяга штанги в нахилі", weightInput: "70", sets: 3, reps: 8)
        let pullups = WorkoutDraftExercise(name: "Підтягування", weightInput: "", sets: 4, reps: 10)

        #expect(bench.isValid)
        #expect(bench.parsedWeight == 82.5)
        #expect(abs(bench.volume - 1980.0) < 0.001)
        #expect(pullups.parsedWeight == 0.0)
        #expect(pullups.volume == 0.0)

        let invalidEmptyName = WorkoutDraftExercise(name: "   ", weightInput: "50", sets: 3, reps: 5)
        let invalidWeight = WorkoutDraftExercise(name: "Присідання", weightInput: "-20", sets: 3, reps: 5)
        #expect(!invalidEmptyName.isValid)
        #expect(!invalidWeight.isValid)
        #expect(WorkoutAnalytics.createWorkout(name: "Тест", drafts: [invalidWeight], in: context) == nil)
        #expect(WorkoutAnalytics.createWorkout(name: "Порожнє", drafts: [], in: context) == nil)

        let created = WorkoutAnalytics.createWorkout(
            name: " Верх тіла ",
            drafts: [bench, row, pullups],
            in: context
        )
        #expect(created != nil)
        #expect(created?.name == "Верх тіла")
        #expect(created?.exercises.count == 3)
        // 82.5*24 (1980) + 70*24 (1680) + 0 = 3660
        #expect(abs((created?.totalWeight ?? 0) - 3660.0) < 0.001)
    }

    @Test func templateDraftAdjustmentCreatesWorkoutWithoutMutatingTemplate() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext

        let template = Template(
            name: "День ніг",
            exercises: [
                Exercise(exerciseName: "Присідання", weight: 100, sets: 4, reps: 5),
                Exercise(exerciseName: "Румунська тяга", weight: 80, sets: 3, reps: 8)
            ]
        )
        context.insert(template)
        try context.save()

        var drafts = WorkoutDraftExercise.from(template: template)
        #expect(drafts.count == 2)

        // Підвищуємо робочу вагу у вправі «Присідання» в чернетці перед збереженням тренування
        let squatIndex = try #require(drafts.firstIndex(where: { $0.name == "Присідання" }))
        drafts[squatIndex].weightInput = "105"
        drafts.append(WorkoutDraftExercise(name: "Випади", weightInput: "40", sets: 3, reps: 10))

        let workout = WorkoutAnalytics.createWorkout(
            name: template.name,
            drafts: drafts,
            defaultName: template.name,
            in: context
        )

        #expect(workout?.exercises.count == 3)
        // 105*20 (2100) + 80*24 (1920) + 40*30 (1200) = 5220
        #expect(workout?.totalWeight == 5220)

        // Шаблон залишається незмінним
        #expect(template.execrcises.count == 2)
        #expect(template.execrcises.first(where: { $0.exerciseName == "Присідання" })?.weight == 100)
    }

    @Test func updatingWorkoutRecalculatesTotalWeightAndCleansUpOldExercises() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext

        let initialDate = Date(timeIntervalSince1970: 1_700_000_000)
        let workout = try #require(
            WorkoutAnalytics.createWorkout(
                name: "Силове А",
                date: initialDate,
                drafts: [
                    WorkoutDraftExercise(name: "Присідання", weight: 90, sets: 3, reps: 5),
                    WorkoutDraftExercise(name: "Жим лежачи", weight: 70, sets: 3, reps: 8)
                ],
                in: context
            )
        )
        #expect(workout.totalWeight == 3030)

        let updatedDate = initialDate.addingTimeInterval(3600)
        let didUpdate = WorkoutAnalytics.updateWorkout(
            workout,
            name: "Силове А (оновлено)",
            date: updatedDate,
            drafts: [
                WorkoutDraftExercise(name: "Присідання", weightInput: "100", sets: 4, reps: 5)
            ],
            in: context
        )

        #expect(didUpdate)
        #expect(workout.name == "Силове А (оновлено)")
        #expect(workout.date == updatedDate)
        #expect(workout.exercises.count == 1)
        #expect(workout.totalWeight == 2000)

        let allExercisesInStore = try context.fetch(FetchDescriptor<Exercise>())
        #expect(allExercisesInStore.count == 1)
    }

    @Test func updatingTemplateReplacesExercisesWithoutAffectingSavedWorkouts() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext

        let template = Template(
            name: "База",
            exercises: [
                Exercise(exerciseName: "Станова тяга", weight: 120, sets: 3, reps: 5)
            ]
        )
        context.insert(template)
        try context.save()

        let savedWorkout = try #require(
            WorkoutAnalytics.createWorkout(
                name: template.name,
                drafts: WorkoutDraftExercise.from(template: template),
                in: context
            )
        )

        let didUpdateTemplate = WorkoutAnalytics.updateTemplate(
            template,
            name: "База 2.0",
            drafts: [
                WorkoutDraftExercise(name: "Станова тяга", weightInput: "130", sets: 4, reps: 4),
                WorkoutDraftExercise(name: "Планка", weightInput: "0", sets: 3, reps: 1)
            ],
            in: context
        )

        #expect(didUpdateTemplate)
        #expect(template.name == "База 2.0")
        #expect(template.execrcises.count == 2)

        // Раніше збережене тренування не змінилося
        #expect(savedWorkout.name == "База")
        #expect(savedWorkout.exercises.count == 1)
        #expect(savedWorkout.totalWeight == 1800)

        // У базі рівно 2 вправи шаблону + 1 вправа збереженого тренування (без сиріт)
        let allExercises = try context.fetch(FetchDescriptor<Exercise>())
        #expect(allExercises.count == 3)
    }

    @Test func exerciseProgressAndUniqueNamesAggregateCaseInsensitivelyAndChronologically() {
        let now = Date()
        let day: TimeInterval = 86_400

        let w1 = WorkoutRecord(
            exercises: [
                Exercise(exerciseName: "Присідання", weight: 95, sets: 3, reps: 5),
                Exercise(exerciseName: "Жим лежачи", weight: 75, sets: 3, reps: 6)
            ],
            date: now.addingTimeInterval(-10 * day),
            name: "День 1"
        )
        let w2 = WorkoutRecord(
            exercises: [
                Exercise(exerciseName: " присідання ", weight: 100, sets: 3, reps: 5),
                Exercise(exerciseName: "Присідання", weight: 105, sets: 1, reps: 3)
            ],
            date: now.addingTimeInterval(-3 * day),
            name: "День 2"
        )

        // Передаємо у зворотному порядку (як із @Query reverse), перевіряємо хронологічне сортування
        let names = WorkoutAnalytics.uniqueExerciseNames(from: [w2, w1])
        #expect(names.count == 2)

        let progress = WorkoutAnalytics.exerciseProgress(
            for: "ПРИСІДАННЯ",
            in: [w2, w1]
        )
        #expect(progress.count == 2)
        #expect(progress[0].workoutName == "День 1")
        #expect(progress[0].maxWeight == 95)
        #expect(progress[1].workoutName == "День 2")
        #expect(progress[1].maxWeight == 105)
        #expect(WorkoutChartMetric.allCases.count == 2)
    }

    @Test func offlineBuiltInCatalogLoadsFromBundledJSONWithUniqueExercisesAcrossAllCategories() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext

        let appBundle = Bundle(for: WorkoutRecord.self)
        let jsonURL = try #require(
            appBundle.url(forResource: ExerciseCatalog.builtInResourceName, withExtension: "json")
        )
        let reloadedFromBundle = ExerciseCatalog.loadBuiltInExercises(from: appBundle)
        #expect(FileManager.default.fileExists(atPath: jsonURL.path))
        #expect(reloadedFromBundle.count == 53)
        #expect(ExerciseCatalog.builtInExercises == reloadedFromBundle)
        #expect(ExerciseCatalog.builtInExercises.allSatisfy { !$0.isCustom && $0.customExerciseID == nil })

        for category in ExerciseCategory.allCases {
            #expect(ExerciseCatalog.builtInExercises.contains(where: { $0.category == category }))
        }

        let uniqueIDs = Set(ExerciseCatalog.builtInExercises.map(\.id))
        let uniqueNames = Set(
            ExerciseCatalog.builtInExercises.map { WorkoutAnalytics.normalizedExerciseKey($0.name) }
        )
        #expect(uniqueIDs.count == ExerciseCatalog.builtInExercises.count)
        #expect(uniqueNames.count == ExerciseCatalog.builtInExercises.count)

        // Повторне отримання об'єднаного каталогу не створює жодних дублікатів у локальній БД
        let firstLoad = ExerciseCatalog.mergedExercises(customExercises: [])
        let secondLoad = ExerciseCatalog.mergedExercises(customExercises: [])
        #expect(firstLoad == secondLoad)
        #expect(try context.fetch(FetchDescriptor<CustomExercise>()).isEmpty)
    }

    @Test func customExercisesPersistLocallyPreventDuplicatesAndNeverGetOverwrittenByCatalogUpdates() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext

        // Порожня або дублююча вбудовану базу назва відхиляється
        #expect(ExerciseCatalog.validateCustomExerciseName("   ", existingCustomExercises: []) != nil)
        #expect(
            ExerciseCatalog.validateCustomExerciseName(
                " жИм Штанги Лежачи ",
                existingCustomExercises: []
            ) != nil
        )

        let created = try #require(
            ExerciseCatalog.addCustomExercise(
                name: "  Присідання з ланцюгами ",
                category: .explosiveAndTrack,
                notes: "Вибуховий режим",
                existingCustomExercises: [],
                in: context
            )
        )
        #expect(created.name == "Присідання з ланцюгами")
        #expect(created.category == .explosiveAndTrack)

        let storedCustom = try context.fetch(FetchDescriptor<CustomExercise>())
        #expect(storedCustom.count == 1)

        // Повторне додавання тієї ж власної вправи (без урахування регістру) блокується
        #expect(
            ExerciseCatalog.addCustomExercise(
                name: "присідання з ланцюгами",
                category: .legs,
                existingCustomExercises: storedCustom,
                in: context
            ) == nil
        )

        // Симуляція оновлення вбудованого каталогу, де з'явилася вправа з такою самою назвою:
        // власна вправа користувача зберігає пріоритет та категорію і не перезаписується
        let updatedBuiltIn = ExerciseCatalog.builtInExercises + [
            CatalogExerciseItem(
                id: "builtin.chains_squat_v2",
                name: "Присідання з ланцюгами",
                category: .legs
            )
        ]
        let mergedAfterCatalogUpdate = ExerciseCatalog.mergedExercises(
            customExercises: storedCustom,
            builtIn: updatedBuiltIn
        )
        let matchingItems = mergedAfterCatalogUpdate.filter {
            WorkoutAnalytics.normalizedExerciseKey($0.name)
                == WorkoutAnalytics.normalizedExerciseKey("Присідання з ланцюгами")
        }
        #expect(matchingItems.count == 1)
        #expect(matchingItems.first?.isCustom == true)
        #expect(matchingItems.first?.category == .explosiveAndTrack)

        // Пошук працює за назвою, категорією та аліасами
        let aliasMatches = ExerciseCatalog.filterExercises(
            customExercises: storedCustom,
            searchQuery: "rdl"
        )
        #expect(aliasMatches.contains(where: { $0.name == "Румунська станова тяга" }))

        let suggestions = ExerciseCatalog.quickSuggestions(
            query: "ланцюг",
            customExercises: storedCustom
        )
        #expect(suggestions.first == "Присідання з ланцюгами")

        // Видалення власної вправи очищує локальну БД, не зачіпаючи вбудований каталог
        ExerciseCatalog.deleteCustomExercise(created, in: context)
        #expect(try context.fetch(FetchDescriptor<CustomExercise>()).isEmpty)
        #expect(ExerciseCatalog.mergedExercises(customExercises: []).count == ExerciseCatalog.builtInExercises.count)
    }

    @Test func setWeightChangesCascadeForwardToSubsequentSetsAndTrackSetCompletion() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext

        var draft = WorkoutDraftExercise(
            name: "Присідання зі штангою на спині",
            setDrafts: WorkoutDraftExercise.makeUniformSetDrafts(weightInput: "", sets: 4, reps: 5)
        )

        // 1. Введення ваги в 1-му підході каскадно оновлює підходи 1...4
        draft.updateSetWeight(at: 0, to: "85")
        #expect(draft.setDrafts.map(\.weightInput) == ["85", "85", "85", "85"])

        // 2. Зміна ваги в 2-му підході каскадно оновлює 2-й та всі наступні підходи (2, 3, 4), не змінюючи 1-й
        draft.updateSetWeight(at: 1, to: "92,5")
        #expect(draft.setDrafts.map(\.weightInput) == ["85", "92,5", "92,5", "92,5"])

        // 3. Зміна ваги в 3-му підході каскадно оновлює 3-й і 4-й підходи, зберігаючи 1-й і 2-й
        draft.updateSetWeight(at: 2, to: "97,5")
        draft.updateSetReps(at: 2, to: 3)
        draft.updateSetReps(at: 3, to: 3)
        #expect(draft.setDrafts.map(\.weightInput) == ["85", "92,5", "97,5", "97,5"])

        // 4. Додавання 5-го підходу успадковує вагу й повтори попереднього (4-го) підходу
        draft.updateSetCount(5)
        #expect(draft.sets == 5)
        #expect(draft.setDrafts[4].weightInput == "97,5")
        #expect(draft.setDrafts[4].reps == 3)

        // Відсікаємо назад до 4 підходів
        draft.updateSetCount(4)
        #expect(draft.sets == 4)

        // 5. Перевірка чекбоксів виконання підходів та підсвічування виконаної вправи
        #expect(draft.completedSetsCount == 0)
        #expect(!draft.isExerciseCompleted)
        draft.toggleSetCompletion(at: 0)
        draft.toggleSetCompletion(at: 1)
        #expect(draft.completedSetsCount == 2)
        #expect(!draft.isExerciseCompleted)

        draft.setAllSetsCompleted(true)
        #expect(draft.completedSetsCount == 4)
        #expect(draft.isExerciseCompleted)

        let summary = WorkoutDraftExercise.completionProgress(for: [draft])
        #expect(summary.completedSets == 4)
        #expect(summary.totalSets == 4)
        #expect(summary.completedExercises == 1)
        #expect(summary.totalExercises == 1)

        // Некоректне введення в будь-якому підході блокує збереження
        draft.updateSetWeight(at: 3, to: "abc")
        #expect(!draft.isValid)
        #expect(draft.makeExercise() == nil)

        // Відновлюємо валідну вагу 4-го підходу (100 кг × 3)
        draft.updateSetWeight(at: 3, to: "100")
        #expect(draft.isValid)
        #expect(draft.setDrafts.map(\.weightInput) == ["85", "92,5", "97,5", "100"])

        // Очікуваний тоннаж: 85*5 (425) + 92.5*5 (462.5) + 97.5*3 (292.5) + 100*3 (300) = 1480.0
        #expect(abs(draft.volume - 1480.0) < 0.001)

        let created = try #require(
            WorkoutAnalytics.createWorkout(
                name: "Піраміда ніг",
                drafts: [draft],
                in: context
            )
        )
        #expect(abs(created.totalWeight - 1480.0) < 0.001)

        let savedExercise = try #require(created.exercises.first)
        #expect(savedExercise.setWeights == [85.0, 92.5, 97.5, 100.0])
        #expect(savedExercise.setReps == [5, 5, 3, 3])
        #expect(savedExercise.maxSetWeight == 100.0)
        #expect(!savedExercise.hasUniformSets)
        #expect(savedExercise.formattedSetsSummary == "85×5, 92.5×5, 97.5×3, 100×3 кг")

        let progress = WorkoutAnalytics.exerciseProgress(
            for: "присідання зі штангою на спині",
            in: [created]
        )
        #expect(progress.count == 1)
        #expect(progress.first?.maxWeight == 100.0)
        #expect(abs((progress.first?.totalVolume ?? 0) - 1480.0) < 0.001)
    }

    @Test func templateRepeatWorkoutAndExerciseSelectionPrefillFromLatestExecutedHistory() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext

        let now = Date(timeIntervalSince1970: 1_750_000_000)
        let day: TimeInterval = 86_400

        // Шаблон зі стартовими («старими») вагами
        let template = Template(
            name: "Силова база",
            exercises: [
                Exercise(exerciseName: "Жим штанги лежачи", weight: 70, sets: 3, reps: 8),
                Exercise(exerciseName: "Румунська станова тяга", weight: 80, sets: 3, reps: 10)
            ]
        )
        context.insert(template)

        // Старіше тренування (7 днів тому)
        let olderWorkout = WorkoutRecord(
            exercises: [
                Exercise(
                    exerciseName: "Жим штанги лежачи",
                    weight: 80,
                    sets: 3,
                    reps: 6,
                    setWeights: [75, 80, 80],
                    setReps: [6, 6, 5]
                ),
                Exercise(
                    exerciseName: "Підтягування прямим хватом",
                    weight: 10,
                    sets: 3,
                    reps: 8,
                    setWeights: [10, 10, 10],
                    setReps: [8, 8, 7]
                )
            ],
            date: now.addingTimeInterval(-7 * day),
            name: "Верх А"
        )
        context.insert(olderWorkout)

        // Найновіше тренування (2 дні тому) з прогресією у жимі лежачи
        let latestWorkout = WorkoutRecord(
            exercises: [
                Exercise(
                    exerciseName: " жим штанги лежачи ",
                    weight: 87.5,
                    sets: 4,
                    reps: 5,
                    setWeights: [82.5, 85.0, 87.5, 87.5],
                    setReps: [5, 5, 4, 4]
                )
            ],
            date: now.addingTimeInterval(-2 * day),
            name: "Верх Б"
        )
        context.insert(latestWorkout)
        try context.save()

        let history = [olderWorkout, latestWorkout]

        // 1. Тренування за шаблоном підтягує останні ваги/повтори жиму з latestWorkout,
        // а для ще не виконуваної румунської тяги залишає значення з шаблону
        let templateDrafts = WorkoutDraftExercise.from(template: template, history: history)
        #expect(templateDrafts.count == 2)
        let benchFromTemplate = try #require(templateDrafts.first(where: { $0.name == "Жим штанги лежачи" }))
        #expect(benchFromTemplate.parsedSetWeights == [82.5, 85.0, 87.5, 87.5])
        #expect(benchFromTemplate.setDrafts.map(\.reps) == [5, 5, 4, 4])

        let rdlFromTemplate = try #require(templateDrafts.first(where: { $0.name == "Румунська станова тяга" }))
        #expect(rdlFromTemplate.parsedSetWeights == [80, 80, 80])
        #expect(rdlFromTemplate.setDrafts.map(\.reps) == [10, 10, 10])

        // 2. Повторення olderWorkout підтягує актуальніші ваги жиму з latestWorkout і останні ваги підтягувань з olderWorkout
        let repeatedDrafts = WorkoutDraftExercise.from(repeatingWorkout: olderWorkout, history: history)
        #expect(repeatedDrafts.count == 2)
        let repeatedBench = try #require(repeatedDrafts.first(where: { $0.name == "Жим штанги лежачи" }))
        #expect(repeatedBench.parsedSetWeights == [82.5, 85.0, 87.5, 87.5])
        #expect(repeatedBench.setDrafts.map(\.reps) == [5, 5, 4, 4])

        let repeatedPullups = try #require(repeatedDrafts.first(where: { $0.name == "Підтягування прямим хватом" }))
        #expect(repeatedPullups.parsedSetWeights == [10, 10, 10])
        #expect(repeatedPullups.setDrafts.map(\.reps) == [8, 8, 7])

        // 3. Прямий вибір вправи в конструкторі також підтягує останнє виконання
        let prefillFound = WorkoutDraftExercise.prefilledSetDrafts(
            for: "ЖИМ ШТАНГИ ЛЕЖАЧИ",
            history: history
        )
        #expect(prefillFound.didPrefillFromHistory)
        #expect(prefillFound.sets.count == 4)
        #expect(prefillFound.sets.map(\.reps) == [5, 5, 4, 4])

        let prefillNew = WorkoutDraftExercise.prefilledSetDrafts(
            for: "Фронтальні присідання",
            history: history,
            fallbackSets: 3,
            fallbackReps: 6
        )
        #expect(!prefillNew.didPrefillFromHistory)
        #expect(prefillNew.sets.count == 3)
        #expect(prefillNew.sets.allSatisfy { $0.weightInput.isEmpty && $0.reps == 6 })
    }

    @Test func exerciseLightweightMigrationAddsOptionalSetWeightsAndSetRepsWithoutDataLoss() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("ExerciseStage53Migration-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let storeURL = tempDir.appendingPathComponent("TrainingTracker.store")
        let exerciseID = UUID()

        do {
            let legacySchema = Schema(versionedSchema: PreStage53ExerciseSchema.self)
            let legacyConfig = ModelConfiguration(schema: legacySchema, url: storeURL, cloudKitDatabase: .none)
            let legacyContainer = try ModelContainer(for: legacySchema, configurations: [legacyConfig])
            let legacyContext = legacyContainer.mainContext

            let legacyExercise = PreStage53ExerciseSchema.Exercise(
                id: exerciseID,
                exerciseName: "Станова тяга",
                weight: 140,
                sets: 3,
                reps: 5
            )
            legacyContext.insert(legacyExercise)
            try legacyContext.save()
        }

        let currentSchema = Schema([
            WorkoutRecord.self,
            Exercise.self,
            JumpRecord.self,
            Template.self,
            SprintRecord.self,
            AthleteProfile.self,
            CustomExercise.self
        ])
        let currentConfig = ModelConfiguration(schema: currentSchema, url: storeURL, cloudKitDatabase: .none)
        let migratedContainer = try ModelContainer(for: currentSchema, configurations: [currentConfig])
        let migratedContext = migratedContainer.mainContext

        let exercises = try migratedContext.fetch(FetchDescriptor<Exercise>())
        #expect(exercises.count == 1)
        let migrated = try #require(exercises.first)
        #expect(migrated.id == exerciseID)
        #expect(migrated.exerciseName == "Станова тяга")
        #expect(migrated.setWeights == nil)
        #expect(migrated.setReps == nil)
        #expect(migrated.resolvedSetWeights == [140, 140, 140])
        #expect(migrated.resolvedSetReps == [5, 5, 5])
        #expect(migrated.totalVolume == 2100)
        #expect(migrated.formattedSetsSummary == "140.0 кг | 3×5")
    }

    @Test func backupRoundTripsVariableSetWeightsAndImportsLegacyExercisePayloads() throws {
        let sourceContainer = try makeInMemoryContainer()
        let sourceContext = sourceContainer.mainContext

        let variableWorkout = WorkoutRecord(
            exercises: [
                Exercise(
                    exerciseName: "Взяття штанги на груди",
                    weight: 85,
                    sets: 3,
                    reps: 3,
                    setWeights: [75, 80, 85],
                    setReps: [3, 3, 2]
                )
            ],
            date: Date(timeIntervalSince1970: 1_750_100_000),
            name: "Вибухова тяга"
        )
        sourceContext.insert(variableWorkout)
        try sourceContext.save()

        // JSON та CSV експорт/імпорт зберігають індивідуальні ваги й повтори підходів
        let jsonData = try LocalBackupService.exportData(format: .json, from: sourceContext)
        let csvData = try LocalBackupService.exportData(format: .csv, from: sourceContext)

        let jsonTargetContainer = try makeInMemoryContainer()
        let jsonSummary = try LocalBackupService.importData(jsonData, into: jsonTargetContainer.mainContext)
        #expect(jsonSummary.workoutsImported == 1)
        let jsonExercise = try #require(
            try jsonTargetContainer.mainContext.fetch(FetchDescriptor<WorkoutRecord>()).first?.exercises.first
        )
        #expect(jsonExercise.setWeights == [75, 80, 85])
        #expect(jsonExercise.setReps == [3, 3, 2])
        // 75*3 (225) + 80*3 (240) + 85*2 (170) = 635
        #expect(jsonExercise.totalVolume == 635)

        let csvTargetContainer = try makeInMemoryContainer()
        let csvSummary = try LocalBackupService.importData(csvData, into: csvTargetContainer.mainContext)
        #expect(csvSummary.workoutsImported == 1)
        let csvExercise = try #require(
            try csvTargetContainer.mainContext.fetch(FetchDescriptor<WorkoutRecord>()).first?.exercises.first
        )
        #expect(csvExercise.setWeights == [75, 80, 85])
        #expect(csvExercise.setReps == [3, 3, 2])

        // Імпорт старого JSON-бекапу без ключів `setWeights` / `setReps` працює без помилок
        let legacyJSON = """
        {
          "customExercises": [],
          "exportedAt": "2026-01-10T10:00:00Z",
          "jumps": [],
          "schemaVersion": 1,
          "sprints": [],
          "templates": [],
          "workouts": [
            {
              "date": "2026-01-10T09:00:00Z",
              "exercises": [
                {
                  "exerciseName": "Присідання зі штангою на спині",
                  "id": "\(UUID().uuidString)",
                  "reps": 5,
                  "sets": 4,
                  "weight": 100
                }
              ],
              "id": "\(UUID().uuidString)",
              "name": "Старий бекап",
              "totalWeight": 2000
            }
          ]
        }
        """
        let legacyContainer = try makeInMemoryContainer()
        let legacySummary = try LocalBackupService.importData(Data(legacyJSON.utf8), into: legacyContainer.mainContext)
        #expect(legacySummary.workoutsImported == 1)
        let importedLegacyWorkout = try #require(
            try legacyContainer.mainContext.fetch(FetchDescriptor<WorkoutRecord>()).first
        )
        #expect(importedLegacyWorkout.totalWeight == 2000)
        #expect(importedLegacyWorkout.exercises.first?.resolvedSetWeights == [100, 100, 100, 100])
    }

    @Test func equipmentMeasurementCombinationsAndCatalogEquipmentFilteringWorkOffline() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext

        // Усі 53 вбудовані вправи мають допустимі комбінації обладнання й одиниць виміру
        #expect(ExerciseCatalog.builtInExercises.count == 53)
        for item in ExerciseCatalog.builtInExercises {
            #expect(item.equipment.isAllowed(item.measurementType))
        }

        // Недопустима комбінація автоматично нормалізується до дефолтної для обладнання
        #expect(EquipmentType.barbell.normalizedMeasurementType(.repsOnly) == .weightAndReps)
        #expect(EquipmentType.resistanceBand.normalizedMeasurementType(.weightAndReps) == .repsOnly)
        #expect(EquipmentType.bodyweight.isAllowed(.repsOnly))
        #expect(EquipmentType.bodyweight.isAllowed(.weightAndReps))
        #expect(EquipmentType.bodyweight.isAllowed(.durationSeconds))

        // Власна вправа з гирею зберігає обладнання й одиниці виміру та фільтрується за обладнанням
        let kettlebellCustom = try #require(
            ExerciseCatalog.addCustomExercise(
                name: "Махи гирею двома руками",
                category: .explosiveAndTrack,
                equipment: .kettlebell,
                measurementType: .weightAndReps,
                existingCustomExercises: [],
                in: context
            )
        )
        #expect(kettlebellCustom.equipment == .kettlebell)
        #expect(kettlebellCustom.measurementType == .weightAndReps)

        let storedCustom = try context.fetch(FetchDescriptor<CustomExercise>())
        let kettlebellFiltered = ExerciseCatalog.filterExercises(
            customExercises: storedCustom,
            equipment: .kettlebell
        )
        #expect(kettlebellFiltered.count == 1)
        #expect(kettlebellFiltered.first?.name == "Махи гирею двома руками")

        let bodyweightCoreFiltered = ExerciseCatalog.filterExercises(
            customExercises: storedCustom,
            category: .armsAndCore,
            equipment: .bodyweight
        )
        #expect(bodyweightCoreFiltered.contains(where: { $0.name == "Планка" && $0.measurementType == .durationSeconds }))
        #expect(bodyweightCoreFiltered.allSatisfy { $0.category == .armsAndCore && $0.equipment == .bodyweight })
    }

    @Test func tonnageCountsStrictlyWeightedExercisesAndProgressAdaptsToMeasurementUnits() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext
        let day: TimeInterval = 86_400
        let baseDate = Date(timeIntervalSince1970: 1_760_000_000)

        var squatDraft = WorkoutDraftExercise(
            name: "Присідання зі штангою на спині",
            equipment: .barbell,
            measurementType: .weightAndReps,
            setDrafts: [
                WorkoutDraftSet(weightInput: "100", reps: 5),
                WorkoutDraftSet(weightInput: "110", reps: 5)
            ]
        )
        #expect(squatDraft.volume == 1050)

        var plankDraft = WorkoutDraftExercise(
            name: "Планка",
            equipment: .bodyweight,
            measurementType: .durationSeconds,
            setDrafts: [
                WorkoutDraftSet(weightInput: "", reps: 60),
                WorkoutDraftSet(weightInput: "", reps: 75)
            ]
        )
        #expect(plankDraft.isValid)
        #expect(plankDraft.volume == 0)

        let pullupsRepsOnly = WorkoutDraftExercise(
            name: "Підтягування прямим хватом",
            equipment: .bodyweight,
            measurementType: .repsOnly,
            setDrafts: [
                WorkoutDraftSet(weightInput: "", reps: 12),
                WorkoutDraftSet(weightInput: "", reps: 10)
            ]
        )
        #expect(pullupsRepsOnly.isValid)
        #expect(pullupsRepsOnly.volume == 0)

        let sledPushDraft = WorkoutDraftExercise(
            name: "Штовхання саней",
            equipment: .sled,
            measurementType: .weightAndDistance,
            setDrafts: [
                WorkoutDraftSet(weightInput: "60", reps: 20),
                WorkoutDraftSet(weightInput: "60", reps: 20)
            ]
        )
        // Вагова дистанційна вправа: 60 кг за кожен прохід (2 × 60 = 120 кг без множення на 20 м)
        #expect(sledPushDraft.volume == 120)

        let session1 = try #require(
            WorkoutAnalytics.createWorkout(
                name: "Змішана сесія 1",
                date: baseDate,
                drafts: [squatDraft, plankDraft, pullupsRepsOnly, sledPushDraft],
                in: context
            )
        )
        // Тоннаж тренування = лише вагові вправи: 1050 (присід) + 0 (планка) + 0 (підтягування) + 120 (сани) = 1170 кг
        #expect(abs(session1.totalWeight - 1170.0) < 0.001)

        let savedPlank = try #require(session1.exercises.first(where: { $0.exerciseName == "Планка" }))
        #expect(savedPlank.formattedSetsSummary == "60/75 сек")
        #expect(savedPlank.totalVolume == 0)

        let savedPullups = try #require(session1.exercises.first(where: { $0.exerciseName == "Підтягування прямим хватом" }))
        #expect(savedPullups.formattedSetsSummary == "12/10 повт.")
        #expect(savedPullups.totalVolume == 0)

        let savedSled = try #require(session1.exercises.first(where: { $0.exerciseName == "Штовхання саней" }))
        #expect(savedSled.formattedSetsSummary == "60.0 кг | 2×20 м")

        // Друга сесія з прогресією у планці (90 сек) та присіданнях (120 кг)
        squatDraft.updateSetWeight(at: 0, to: "120")
        plankDraft.updateSetReps(at: 1, to: 90)
        _ = try #require(
            WorkoutAnalytics.createWorkout(
                name: "Змішана сесія 2",
                date: baseDate.addingTimeInterval(3 * day),
                drafts: [squatDraft, plankDraft],
                in: context
            )
        )

        let allWorkouts = try context.fetch(FetchDescriptor<WorkoutRecord>())
        let plankProgress = WorkoutAnalytics.exerciseProgress(for: "Планка", in: allWorkouts)
        #expect(plankProgress.count == 2)
        #expect(plankProgress.map(\.measurementType) == [.durationSeconds, .durationSeconds])
        #expect(plankProgress.map(\.primaryChartValue) == [75.0, 90.0])
        #expect(plankProgress.allSatisfy { $0.totalVolume == 0 })

        let squatProgress = WorkoutAnalytics.exerciseProgress(for: "Присідання зі штангою на спині", in: allWorkouts)
        #expect(squatProgress.map(\.primaryChartValue) == [110.0, 120.0])

        // JSON та CSV бекап зберігають обладнання й тип вимірювання власних вправ і підходів
        _ = try #require(
            ExerciseCatalog.addCustomExercise(
                name: "Фермерська прогулянка з гирями",
                category: .armsAndCore,
                equipment: .kettlebell,
                measurementType: .weightAndDistance,
                existingCustomExercises: [],
                in: context
            )
        )

        let jsonBackup = try LocalBackupService.exportData(format: .json, from: context)
        let csvBackup = try LocalBackupService.exportData(format: .csv, from: context)

        for backupData in [jsonBackup, csvBackup] {
            let targetContainer = try makeInMemoryContainer()
            let summary = try LocalBackupService.importData(backupData, into: targetContainer.mainContext)
            #expect(summary.workoutsImported == 2)
            #expect(summary.customExercisesImported == 1)

            let importedCustom = try #require(
                try targetContainer.mainContext.fetch(FetchDescriptor<CustomExercise>()).first
            )
            #expect(importedCustom.equipment == .kettlebell)
            #expect(importedCustom.measurementType == .weightAndDistance)

            let importedWorkouts = try targetContainer.mainContext.fetch(FetchDescriptor<WorkoutRecord>())
            let importedSession1 = try #require(importedWorkouts.first(where: { $0.name == "Змішана сесія 1" }))
            #expect(abs(importedSession1.totalWeight - 1170.0) < 0.001)
            let importedPlank = try #require(importedSession1.exercises.first(where: { $0.exerciseName == "Планка" }))
            #expect(importedPlank.resolvedEquipment == .bodyweight)
            #expect(importedPlank.resolvedMeasurementType == .durationSeconds)
            #expect(importedPlank.totalVolume == 0)
        }
    }
}

private enum PreStage53ExerciseSchema: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }
    static var models: [any PersistentModel.Type] { [Exercise.self] }

    @Model
    final class Exercise {
        var id: UUID
        var exerciseName: String
        var weight: Double
        var sets: Int
        var reps: Int

        init(id: UUID = UUID(), exerciseName: String, weight: Double, sets: Int, reps: Int) {
            self.id = id
            self.exerciseName = exerciseName
            self.weight = weight
            self.sets = sets
            self.reps = reps
        }
    }
}
