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
}
