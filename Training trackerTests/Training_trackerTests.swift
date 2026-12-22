import Foundation
import SwiftData
import Testing
@testable import Training_tracker

@MainActor
struct Training_trackerTests {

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

    @Test func workoutRecordCalculatesTotalWeightFromExercises() async throws {
        let exercises = [
            Exercise(exerciseName: "Присідання", weight: 100, sets: 3, reps: 5), // 1500
            Exercise(exerciseName: "Жим", weight: 80, sets: 4, reps: 6)         // 1920
        ]
        let workout = WorkoutRecord(exercises: exercises, name: "Силове")

        #expect(workout.name == "Силове")
        #expect(workout.totalWeight == 3420)
        #expect(workout.exercises.count == 2)
    }

    @Test func templatePersistsAndDeletingClonedWorkoutKeepsTemplateExercisesIntact() async throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext

        let templateExercise = Exercise(exerciseName: "Взяття на груди", weight: 70, sets: 4, reps: 3)
        let template = Template(name: "Вибухова сила", exercises: [templateExercise])
        context.insert(template)
        try context.save()

        // Клонуємо вправи так само, як це робить AddWorkoutView
        let clonedExercises = template.execrcises.map {
            Exercise(
                exerciseName: $0.exerciseName,
                weight: $0.weight,
                sets: $0.sets,
                reps: $0.reps
            )
        }
        let workout = WorkoutRecord(exercises: clonedExercises, name: template.name)
        context.insert(workout)
        try context.save()

        #expect(workout.totalWeight == 840)

        context.delete(workout)
        try context.save()

        let remainingWorkouts = try context.fetch(FetchDescriptor<WorkoutRecord>())
        let remainingTemplates = try context.fetch(FetchDescriptor<Template>())

        #expect(remainingWorkouts.isEmpty)
        #expect(remainingTemplates.count == 1)
        #expect(remainingTemplates.first?.execrcises.count == 1)
        #expect(remainingTemplates.first?.execrcises.first?.exerciseName == "Взяття на груди")
    }

    @Test func swiftDataPersistsAllAppModels() async throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext

        let profile = AthleteProfile(bodyWeightKg: 76.5)
        let jump = JumpRecord(height: 52.0, type: .contermovementJump, flightTime: 0.651)
        let sprint = SprintRecord(distance: 30, time: 4.18, splits: [1.82, 3.01])
        let customExercise = CustomExercise(name: "Стрибки на тумбу з гантелями", category: .explosiveAndTrack)

        context.insert(profile)
        context.insert(jump)
        context.insert(sprint)
        context.insert(customExercise)
        try context.save()

        let profiles = try context.fetch(FetchDescriptor<AthleteProfile>())
        let jumps = try context.fetch(FetchDescriptor<JumpRecord>())
        let sprints = try context.fetch(FetchDescriptor<SprintRecord>())
        let customExercises = try context.fetch(FetchDescriptor<CustomExercise>())

        #expect(profiles.first?.bodyWeightKg == 76.5)
        #expect(jumps.first?.type == .contermovementJump)
        #expect(sprints.first?.splits == [1.82, 3.01])
        #expect(customExercises.first?.name == "Стрибки на тумбу з гантелями")
    }

    @Test func starterDataSeederPopulatesEmptyStoreOnceAndDoesNotReseedAfterDeletion() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext
        let suiteName = "StarterDataSeederTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let now = Date()
        let didSeed = StarterDataSeeder.seedIfNeeded(
            in: context,
            userDefaults: defaults,
            seedKey: "test.seed.v1",
            now: now
        )
        #expect(didSeed == true)

        let workouts = try context.fetch(FetchDescriptor<WorkoutRecord>())
        let templates = try context.fetch(FetchDescriptor<Template>())
        let jumps = try context.fetch(FetchDescriptor<JumpRecord>())
        let sprints = try context.fetch(FetchDescriptor<SprintRecord>())

        #expect(workouts.count == 3)
        #expect(workouts.allSatisfy { $0.totalWeight > 0 && !$0.exercises.isEmpty })
        #expect(templates.count == 1)
        #expect(templates.first?.execrcises.count == 3)
        #expect(jumps.count == 5)
        #expect(jumps.contains { $0.rsi != nil })
        #expect(JumpAnalytics.cnsReadiness(from: jumps) != nil)
        #expect(JumpAnalytics.eccentricUtilizationRatio(from: jumps) != nil)
        #expect(sprints.count == 3)
        #expect(sprints.allSatisfy { !$0.splits.isEmpty && $0.splitDistances != nil })

        // Видалення всіх тренувань не зачіпає вправи стартового шаблону і не викликає повторного засівання
        for workout in workouts {
            context.delete(workout)
        }
        for jump in jumps {
            context.delete(jump)
        }
        for sprint in sprints {
            context.delete(sprint)
        }
        try context.save()

        #expect(try context.fetch(FetchDescriptor<Template>()).first?.execrcises.count == 3)

        let didSeedAgain = StarterDataSeeder.seedIfNeeded(
            in: context,
            userDefaults: defaults,
            seedKey: "test.seed.v1",
            now: now
        )
        #expect(didSeedAgain == false)
        #expect(try context.fetch(FetchDescriptor<WorkoutRecord>()).isEmpty)
        #expect(try context.fetch(FetchDescriptor<JumpRecord>()).isEmpty)
        #expect(try context.fetch(FetchDescriptor<SprintRecord>()).isEmpty)
    }

    @Test func starterDataSeederSkipsNonEmptyCategoriesWithoutOverwritingUserRecords() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext
        let suiteName = "StarterDataSeederPartialTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let existingWorkout = WorkoutRecord(
            exercises: [Exercise(exerciseName: "Класична станова тяга", weight: 140, sets: 3, reps: 3)],
            name: "Моє власне тренування"
        )
        context.insert(existingWorkout)
        try context.save()

        let didSeed = StarterDataSeeder.seedIfNeeded(
            in: context,
            userDefaults: defaults,
            seedKey: "test.seed.partial.v1"
        )
        #expect(didSeed == true)

        let workouts = try context.fetch(FetchDescriptor<WorkoutRecord>())
        let jumps = try context.fetch(FetchDescriptor<JumpRecord>())
        let sprints = try context.fetch(FetchDescriptor<SprintRecord>())

        #expect(workouts.count == 1)
        #expect(workouts.first?.name == "Моє власне тренування")
        #expect(jumps.count == 5)
        #expect(sprints.count == 3)
    }

    @Test func bodyWeightParsingRejectsEmptyAndInvalidInputs() {
        #expect(AthleteProfile.parseBodyWeight("") == nil)
        #expect(AthleteProfile.parseBodyWeight("   \n\t ") == nil)
        #expect(AthleteProfile.parseBodyWeight("0") == nil)
        #expect(AthleteProfile.parseBodyWeight("-72.5") == nil)
        #expect(AthleteProfile.parseBodyWeight("abc") == nil)
        #expect(AthleteProfile.parseBodyWeight("75.5") == 75.5)
        #expect(AthleteProfile.parseBodyWeight(" 82,4 ") == 82.4)
    }

    @Test func saveBodyWeightRejectsEmptyInputWithoutCreatingOrOverwritingProfile() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext

        // Порожнє поле без існуючого профілю не повинно повертати .saved чи створювати запис
        let emptyOutcome = AthleteProfile.saveBodyWeight(from: "   ", existingProfile: nil, in: context)
        #expect(emptyOutcome == .invalidInput)
        #expect(try context.fetch(FetchDescriptor<AthleteProfile>()).isEmpty)

        // Валідне збереження створює профіль
        let validOutcome = AthleteProfile.saveBodyWeight(from: "78,5", existingProfile: nil, in: context)
        #expect(validOutcome == .saved(78.5))
        let createdProfiles = try context.fetch(FetchDescriptor<AthleteProfile>())
        #expect(createdProfiles.count == 1)
        #expect(createdProfiles.first?.bodyWeightKg == 78.5)

        // Порожнє поле не повинно перезаписувати вже збережену вагу чи повертати .saved
        let existing = createdProfiles[0]
        let emptyUpdateOutcome = AthleteProfile.saveBodyWeight(from: "", existingProfile: existing, in: context)
        #expect(emptyUpdateOutcome == .invalidInput)
        #expect(existing.bodyWeightKg == 78.5)

        // Валідне оновлення змінює вагу в наявному профілі без дублювання
        let updateOutcome = AthleteProfile.saveBodyWeight(from: "80.0", existingProfile: existing, in: context)
        #expect(updateOutcome == .saved(80.0))
        let allProfiles = try context.fetch(FetchDescriptor<AthleteProfile>())
        #expect(allProfiles.count == 1)
        #expect(allProfiles.first?.bodyWeightKg == 80.0)
    }

    @Test func saveBodyWeightDismissesKeyboardEvenWhenInputIsInvalid() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext

        var dismissCallCount = 0

        let emptyResult = AthleteProfile.saveBodyWeight(
            from: "",
            existingProfile: nil,
            in: context,
            onDismissKeyboard: { dismissCallCount += 1 }
        )
        #expect(emptyResult == .invalidInput)
        #expect(dismissCallCount == 1)

        let invalidResult = AthleteProfile.saveBodyWeight(
            from: "-15",
            existingProfile: nil,
            in: context,
            onDismissKeyboard: { dismissCallCount += 1 }
        )
        #expect(invalidResult == .invalidInput)
        #expect(dismissCallCount == 2)

        let validResult = AthleteProfile.saveBodyWeight(
            from: "74.5",
            existingProfile: nil,
            in: context,
            onDismissKeyboard: { dismissCallCount += 1 }
        )
        #expect(validResult == .saved(74.5))
        #expect(dismissCallCount == 3)
    }

    @Test func extractedModelEnumsPreserveRawValuesAndBehavior() {
        #expect(JumpType.contermovementJump.rawValue == "Стрибок з контр-рухом")
        #expect(JumpType.contermovementJump.shortName == "CMJ")
        #expect(JumpMeasurementMode.allCases.count == 3)

        #expect(SprintStartType.standing.rawValue == "З місця стоячи")
        #expect(SprintSurface.track.rawValue == "Бігова доріжка")

        let stopwatchState: SprintStopwatchState = .running
        #expect(stopwatchState == SprintStopwatch.State.running)

        let audioPhase: SprintAudioPhase = .onYourMarks
        #expect(audioPhase == SprintAudioStarter.Phase.onYourMarks)
        #expect(audioPhase.statusText == "На старт...")

        #expect(SprintChartMetric.allCases.count == 2)
        #expect(ProgressPeriod.allTime.startDate == nil)
        #expect(ProgressPeriod.week.startDate != nil)

        #expect(CNSReadinessLevel.optimal.title == "Висока готовність")
        #expect(BodyWeightSaveOutcome.saved(75) != .invalidInput)
        #expect(ExerciseCategory.allCases.count == 5)
    }

    @Test func athleteProfileLightweightMigrationDropsRemovedLegacyFields() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("AthleteProfileMigration-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let storeURL = tempDir.appendingPathComponent("TrainingTracker.store")
        let profileID = UUID()

        do {
            let legacySchema = Schema(versionedSchema: LegacyAthleteProfileSchema.self)
            let legacyConfig = ModelConfiguration(schema: legacySchema, url: storeURL)
            let legacyContainer = try ModelContainer(for: legacySchema, configurations: [legacyConfig])
            let legacyContext = legacyContainer.mainContext

            let legacyProfile = LegacyAthleteProfileSchema.AthleteProfile(
                id: profileID,
                bodyWeightKg: 77.4,
                name: "Атлет",
                totalWeight: 1250.0
            )
            legacyContext.insert(legacyProfile)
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
        let currentConfig = ModelConfiguration(schema: currentSchema, url: storeURL)
        let migratedContainer = try ModelContainer(for: currentSchema, configurations: [currentConfig])
        let migratedProfiles = try migratedContainer.mainContext.fetch(FetchDescriptor<AthleteProfile>())

        #expect(migratedProfiles.count == 1)
        #expect(migratedProfiles.first?.id == profileID)
        #expect(migratedProfiles.first?.bodyWeightKg == 77.4)
    }
}

private enum LegacyAthleteProfileSchema: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }
    static var models: [any PersistentModel.Type] { [AthleteProfile.self] }

    @Model
    final class AthleteProfile {
        var id: UUID
        var bodyWeightKg: Double?
        var updatedAt: Date
        var name: String = "Тренування"
        var totalWeight: Double = 0.0

        init(
            id: UUID = UUID(),
            bodyWeightKg: Double? = nil,
            updatedAt: Date = Date(),
            name: String = "Атлет",
            totalWeight: Double = 0.0
        ) {
            self.id = id
            self.bodyWeightKg = bodyWeightKg
            self.updatedAt = updatedAt
            self.name = name
            self.totalWeight = totalWeight
        }
    }
}
