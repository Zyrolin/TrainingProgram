import Foundation
import SwiftData
import Testing
@testable import Training_tracker

@MainActor
struct ProfileHealthAndBackupTests {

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

    // MARK: - AthleteProfile + Міграція SwiftData

    @Test func athleteProfileSaveProfileValidatesHeightWeightCommaAndComputesBMI() throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext

        var keyboardDismissedCount = 0

        let emptyOutcome = AthleteProfile.saveProfile(
            nameInput: "   ",
            heightInput: "",
            weightInput: " ",
            existingProfile: nil,
            in: context,
            onDismissKeyboard: { keyboardDismissedCount += 1 }
        )
        #expect(emptyOutcome == .emptyProfile)
        #expect(keyboardDismissedCount == 1)

        let invalidHeight = AthleteProfile.saveProfile(
            nameInput: "Петро",
            heightInput: "35",
            weightInput: "78,5",
            existingProfile: nil,
            in: context,
            onDismissKeyboard: { keyboardDismissedCount += 1 }
        )
        #expect(invalidHeight == .invalidHeight)

        let invalidWeight = AthleteProfile.saveProfile(
            nameInput: "Петро",
            heightInput: "182,5",
            weightInput: "-5",
            existingProfile: nil,
            in: context,
            onDismissKeyboard: { keyboardDismissedCount += 1 }
        )
        #expect(invalidWeight == .invalidWeight)

        let validOutcome = AthleteProfile.saveProfile(
            nameInput: "  Петро  ",
            heightInput: "180,0",
            weightInput: "77,76",
            existingProfile: nil,
            in: context,
            onDismissKeyboard: { keyboardDismissedCount += 1 }
        )
        #expect(validOutcome == .saved(name: "Петро", heightCm: 180.0, bodyWeightKg: 77.76))

        let savedProfiles = try context.fetch(FetchDescriptor<AthleteProfile>())
        #expect(savedProfiles.count == 1)
        let profile = try #require(savedProfiles.first)
        #expect(profile.name == "Петро")
        #expect(profile.heightCm == 180.0)
        #expect(profile.bodyWeightKg == 77.76)

        let bmi = try #require(profile.bmi)
        #expect(abs(bmi - 24.0) < 0.01)
    }

    @Test func athleteProfileLightweightMigrationAddsOptionalNameAndHeightWithoutDataLoss() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("AthleteProfileStage35Migration-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let storeURL = tempDir.appendingPathComponent("TrainingTracker.store")
        let profileID = UUID()

        do {
            let v2Schema = Schema(versionedSchema: PreStage35AthleteProfileSchema.self)
            let v2Config = ModelConfiguration(schema: v2Schema, url: storeURL, cloudKitDatabase: .none)
            let v2Container = try ModelContainer(for: v2Schema, configurations: [v2Config])
            let v2Context = v2Container.mainContext

            let legacyProfile = PreStage35AthleteProfileSchema.AthleteProfile(
                id: profileID,
                bodyWeightKg: 76.2
            )
            v2Context.insert(legacyProfile)
            try v2Context.save()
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
        let migratedProfiles = try migratedContainer.mainContext.fetch(FetchDescriptor<AthleteProfile>())

        #expect(migratedProfiles.count == 1)
        let migrated = try #require(migratedProfiles.first)
        #expect(migrated.id == profileID)
        #expect(migrated.bodyWeightKg == 76.2)
        #expect(migrated.name == nil)
        #expect(migrated.heightCm == nil)
    }

    // MARK: - HealthKitService (захист від вильоту Info.plist, онбординг, автосинхронізація та експорт після тренування)

    @Test func appleHealthBundleContainsRequiredUkrainianUsageDescriptionsAndGuardsMissingKeys() throws {
        let info = Bundle.main.infoDictionary
        let shareDesc = (info?[AppleHealthStoreAdapter.shareUsageDescriptionKey] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let updateDesc = (info?[AppleHealthStoreAdapter.updateUsageDescriptionKey] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        #expect(!shareDesc.isEmpty)
        #expect(!updateDesc.isEmpty)
        try AppleHealthStoreAdapter.validateUsageDescriptions(in: info)

        #expect(throws: (any Error).self) {
            try AppleHealthStoreAdapter.validateUsageDescriptions(in: nil)
        }
        #expect(throws: (any Error).self) {
            try AppleHealthStoreAdapter.validateUsageDescriptions(
                in: [AppleHealthStoreAdapter.shareUsageDescriptionKey: "Є опис читання"]
            )
        }

        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let freshInterval = AppleHealthStoreAdapter.resolvedWorkoutInterval(
            recordedDate: now,
            durationSeconds: 1_200,
            now: now
        )
        #expect(freshInterval.end == now)
        #expect(freshInterval.start == now.addingTimeInterval(-1_200))

        let pastDate = now.addingTimeInterval(-10_000)
        let historicalInterval = AppleHealthStoreAdapter.resolvedWorkoutInterval(
            recordedDate: pastDate,
            durationSeconds: 1_200,
            now: now
        )
        #expect(historicalInterval.start == pastDate)
        #expect(historicalInterval.end == pastDate.addingTimeInterval(1_200))
    }

    @Test func healthKitOnboardingConnectsOnceEnablesAutoSyncAndSupportsManualSkip() async throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext

        // 1. Сценарій відмови на першому запуску -> ручний режим без автозапитів
        let skipSuite = "HealthKitSkipOnboarding.\(UUID().uuidString)"
        let skipDefaults = try #require(UserDefaults(suiteName: skipSuite))
        defer { skipDefaults.removePersistentDomain(forName: skipSuite) }

        let skipMock = MockHealthKitStore(isHealthDataAvailable: true, latestHeightCm: 185, latestBodyMassKg: 80)
        let skipService = HealthKitService(store: skipMock, userDefaults: skipDefaults)
        #expect(skipService.shouldPresentOnboarding == true)

        skipService.skipOnboarding()
        #expect(skipService.shouldPresentOnboarding == false)
        #expect(skipService.hasCompletedOnboarding == true)
        #expect(skipService.isAutoSyncEnabled == false)

        let skippedRefresh = await skipService.refreshAnthropometryIfAutoSyncEnabled(in: context)
        #expect(skippedRefresh == nil)
        #expect(skipMock.authorizationRequestCount == 0)

        // 2. Сценарій згоди на першому запуску -> автоматичне підтягування при старті та поверненні в додаток
        let connectSuite = "HealthKitConnectOnboarding.\(UUID().uuidString)"
        let connectDefaults = try #require(UserDefaults(suiteName: connectSuite))
        defer { connectDefaults.removePersistentDomain(forName: connectSuite) }

        let connectMock = MockHealthKitStore(isHealthDataAvailable: true, latestHeightCm: 182.0, latestBodyMassKg: 76.5)
        let connectService = HealthKitService(store: connectMock, userDefaults: connectDefaults)
        #expect(connectService.shouldPresentOnboarding == true)

        let initialSnapshot = await connectService.connectAndEnableAutoSync(existingProfile: nil, in: context)
        #expect(initialSnapshot?.heightCm == 182.0)
        #expect(initialSnapshot?.bodyWeightKg == 76.5)
        #expect(connectService.shouldPresentOnboarding == false)
        #expect(connectService.isAutoSyncEnabled == true)

        // Наступний запуск додатку автоматично підтягує оновлену вагу з Apple Health без жодних кнопок
        connectMock.latestBodyMassKg = 77.2
        let relaunchedService = HealthKitService(store: connectMock, userDefaults: connectDefaults)
        #expect(relaunchedService.shouldPresentOnboarding == false)
        #expect(relaunchedService.isAutoSyncEnabled == true)

        let autoRefreshed = await relaunchedService.refreshAnthropometryIfAutoSyncEnabled(in: context)
        #expect(autoRefreshed?.bodyWeightKg == 77.2)

        let profile = try #require(try context.fetch(FetchDescriptor<AthleteProfile>()).first)
        #expect(profile.heightCm == 182.0)
        #expect(profile.bodyWeightKg == 77.2)
    }

    @Test func healthKitPostWorkoutSingleExportMarksWorkoutExportedAndPreventsDuplicates() async throws {
        let suiteName = "HealthKitSingleWorkoutExport.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let mockStore = MockHealthKitStore(isHealthDataAvailable: true)
        let service = HealthKitService(store: mockStore, userDefaults: defaults)

        let finishedWorkout = WorkoutRecord(
            exercises: [Exercise(exerciseName: "Присідання зі штангою на спині", weight: 110, sets: 4, reps: 5)],
            name: "Вечірнє силове"
        )

        #expect(service.isWorkoutExported(finishedWorkout) == false)

        let firstExport = await service.exportWorkout(finishedWorkout)
        #expect(firstExport == true)
        #expect(service.isWorkoutExported(finishedWorkout) == true)
        #expect(mockStore.savedWorkoutNames == ["Вечірнє силове"])

        let duplicateExport = await service.exportWorkout(finishedWorkout)
        #expect(duplicateExport == false)
        #expect(service.isErrorStatus == false)
        #expect(mockStore.savedWorkoutNames.count == 1)
    }

    @Test func healthKitServiceSyncsAnthropometryPreservesNameAndHandlesUnavailableFallback() async throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext

        // 1. Недоступний HealthKit не ламає ручний профіль
        let unavailableMock = MockHealthKitStore(isHealthDataAvailable: false)
        let unavailableService = HealthKitService(store: unavailableMock)
        let existing = AthleteProfile(name: "Петро", heightCm: 181.0, bodyWeightKg: 75.0)
        context.insert(existing)
        try context.save()

        let nilSnapshot = await unavailableService.syncAnthropometry(into: existing, in: context)
        #expect(nilSnapshot == nil)
        #expect(unavailableService.isErrorStatus == true)
        #expect(existing.name == "Петро")
        #expect(existing.heightCm == 181.0)
        #expect(existing.bodyWeightKg == 75.0)

        // 2. Доступний HealthKit оновлює зріст і вагу, зберігаючи ім'я атлета
        let mockStore = MockHealthKitStore(
            isHealthDataAvailable: true,
            latestHeightCm: 183.5,
            latestBodyMassKg: 78.4
        )
        let service = HealthKitService(store: mockStore)
        let snapshot = await service.syncAnthropometry(into: existing, in: context)

        #expect(snapshot?.heightCm == 183.5)
        #expect(snapshot?.bodyWeightKg == 78.4)
        #expect(service.isErrorStatus == false)
        #expect(mockStore.authorizationRequestCount == 1)
        #expect(existing.name == "Петро")
        #expect(existing.heightCm == 183.5)
        #expect(existing.bodyWeightKg == 78.4)

        // 3. Запис оновлених вручну даних назад у HealthKit
        let pushed = await service.pushProfileMeasurementsToHealthKit(heightCm: 184.0, bodyWeightKg: 79.0)
        #expect(pushed == true)
        #expect(mockStore.savedHeightsCm == [184.0])
        #expect(mockStore.savedWeightsKg == [79.0])
    }

    @Test func healthKitServiceExportsWorkoutsWithoutDuplicatingAlreadySyncedOnes() async throws {
        let suiteName = "HealthKitWorkoutExportTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let mockStore = MockHealthKitStore(isHealthDataAvailable: true)
        let service = HealthKitService(store: mockStore)

        let workout1 = WorkoutRecord(
            exercises: [Exercise(exerciseName: "Присідання зі штангою на спині", weight: 100, sets: 4, reps: 5)],
            name: "Силове 1"
        )
        let workout2 = WorkoutRecord(
            exercises: [Exercise(exerciseName: "Взяття штанги на груди", weight: 70, sets: 5, reps: 3)],
            name: "Силове 2"
        )

        let firstCount = await service.exportWorkouts(
            [workout1, workout2],
            userDefaults: defaults,
            exportedKey: "test.hk.exported"
        )
        #expect(firstCount == 2)
        #expect(mockStore.savedWorkoutNames == ["Силове 1", "Силове 2"])

        // Повторний експорт пропускає вже збережені тренування
        let secondCount = await service.exportWorkouts(
            [workout1, workout2],
            userDefaults: defaults,
            exportedKey: "test.hk.exported"
        )
        #expect(secondCount == 0)
        #expect(mockStore.savedWorkoutNames.count == 2)
    }

    // MARK: - Навігація (5 вкладок), головний екран «Стан» та автобекап (Етап 5.2)

    @Test func appTabDefinesFiveTabsStartingWithStatus() {
        #expect(AppTab.allCases == [.status, .workouts, .jumps, .sprints, .progress])
        #expect(AppTab.initial == .status)
        #expect(AppTab.allCases.map(\.title) == ["Стан", "Тренування", "Стрибки", "Спринти", "Прогрес"])
        #expect(HistoryCategory.allCases.map(\.rawValue) == ["Тренування", "Стрибки", "Спринти"])
    }

    @Test func statusAnalyticsComputesRecentActivityAndSprintPersonalRecords() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = Date(timeIntervalSince1970: 1_700_000_000)

        let emptySummary = StatusAnalytics.activitySummary(
            workouts: [],
            jumps: [],
            sprints: [],
            now: now,
            calendar: calendar
        )
        #expect(emptySummary.lastActivityDate == nil)
        #expect(emptySummary.totalEntriesInWindow == 0)
        #expect(emptySummary.lastActivityDescription(now: now, calendar: calendar) == "Ще немає записів")

        let yesterday = calendar.date(byAdding: .day, value: -1, to: now)!
        let fourDaysAgo = calendar.date(byAdding: .day, value: -4, to: now)!
        let tenDaysAgo = calendar.date(byAdding: .day, value: -10, to: now)!

        let workouts = [
            WorkoutRecord(exercises: [], date: tenDaysAgo, name: "Старе"),
            WorkoutRecord(exercises: [], date: fourDaysAgo, name: "Тижневе")
        ]
        let jumps = [
            JumpRecord(date: yesterday, height: 52.0, jump: CountermovementJump())
        ]
        let sprints = [
            SprintRecord(date: fourDaysAgo, distance: 30, time: 4.25),
            SprintRecord(date: yesterday, distance: 30, time: 4.12),
            SprintRecord(date: tenDaysAgo, distance: 20, time: 3.01)
        ]

        let summary = StatusAnalytics.activitySummary(
            workouts: workouts,
            jumps: jumps,
            sprints: sprints,
            now: now,
            windowDays: 7,
            calendar: calendar
        )
        #expect(summary.workoutsInWindow == 1)
        #expect(summary.jumpsInWindow == 1)
        #expect(summary.sprintsInWindow == 2)
        #expect(summary.totalEntriesInWindow == 4)
        #expect(summary.daysSinceLastActivity(now: now, calendar: calendar) == 1)
        #expect(summary.lastActivityDescription(now: now, calendar: calendar) == "Вчора")

        let bestSprints = StatusAnalytics.bestSprintsByDistance(from: sprints)
        #expect(bestSprints[30]?.time == 4.12)
        #expect(bestSprints[20]?.time == 3.01)

        let prDistances = StatusAnalytics.personalRecordDistances(for: bestSprints)
        #expect(prDistances == [10, 20, 30, 60, 100])
    }

    @Test func autoBackupServiceSchedulesWeeklyBackupRotatesFilesAndRestoresOffline() throws {
        let sourceContainer = try makeInMemoryContainer()
        let sourceContext = sourceContainer.mainContext

        sourceContext.insert(AthleteProfile(name: "Петро", heightCm: 182.0, bodyWeightKg: 77.5))
        sourceContext.insert(WorkoutRecord(
            exercises: [Exercise(exerciseName: "Присідання зі штангою на спині", weight: 105, sets: 4, reps: 5)],
            name: "Автобекап силове"
        ))
        try sourceContext.save()

        let suiteName = "AutoBackupServiceTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let tempBackupDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("AutoBackupTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempBackupDir) }

        let baseDate = Date(timeIntervalSince1970: 1_700_000_000)

        // 1. Перший запуск — копії ще немає, вона має створитись
        #expect(AutoBackupService.isBackupDue(now: baseDate, defaults: defaults) == true)
        let firstBackupURL = try #require(
            AutoBackupService.performBackupIfNeeded(
                in: sourceContext,
                now: baseDate,
                defaults: defaults,
                directory: tempBackupDir,
                maxFiles: 3
            )
        )
        #expect(FileManager.default.fileExists(atPath: firstBackupURL.path))
        #expect(AutoBackupService.lastBackupDate(defaults: defaults) == baseDate)

        // 2. Через 3 дні (< 7 днів) повторна автокопія не створюється
        let threeDaysLater = baseDate.addingTimeInterval(3 * 24 * 60 * 60)
        #expect(AutoBackupService.isBackupDue(now: threeDaysLater, defaults: defaults) == false)
        let skippedURL = AutoBackupService.performBackupIfNeeded(
            in: sourceContext,
            now: threeDaysLater,
            defaults: defaults,
            directory: tempBackupDir,
            maxFiles: 3
        )
        #expect(skippedURL == nil)

        // 3. Ротація залишає лише останні maxFiles (3) файлів
        for weekIndex in 1...4 {
            let futureDate = baseDate.addingTimeInterval(Double(weekIndex) * 7 * 24 * 60 * 60)
            let createdURL = AutoBackupService.performBackupIfNeeded(
                in: sourceContext,
                now: futureDate,
                defaults: defaults,
                directory: tempBackupDir,
                maxFiles: 3
            )
            #expect(createdURL != nil)
        }

        let remainingBackups = AutoBackupService.existingBackups(in: tempBackupDir)
        #expect(remainingBackups.count == 3)
        #expect(!remainingBackups.contains(firstBackupURL))

        // 4. Найновіша автокопія повністю відновлюється офлайн через LocalBackupService
        let latestAutoBackupData = try Data(contentsOf: try #require(remainingBackups.first))
        let restoredContainer = try makeInMemoryContainer()
        let restoredSummary = try LocalBackupService.importData(
            latestAutoBackupData,
            into: restoredContainer.mainContext
        )
        #expect(restoredSummary.profileUpdated == true)
        #expect(restoredSummary.workoutsImported == 1)
    }

    // MARK: - Локальне резервне копіювання (JSON та CSV round-trip + дедуплікація)

    @Test func localBackupJSONAndCSVRoundTripPreservesAllEntitiesCustomExercisesAndSkipsDuplicates() throws {
        let sourceContainer = try makeInMemoryContainer()
        let sourceContext = sourceContainer.mainContext

        let profile = AthleteProfile(
            name: "Петро",
            heightCm: 182.0,
            bodyWeightKg: 77.5
        )
        let customExercise = CustomExercise(
            name: "Стрибки зі штангою з паузою, важкі",
            category: .explosiveAndTrack,
            notes: "Пауза 2 с унизу"
        )
        let template = Template(
            name: "Спринт + Сила",
            exercises: [
                Exercise(exerciseName: "Присідання зі штангою на спині", weight: 105, sets: 4, reps: 4)
            ]
        )
        let workout = WorkoutRecord(
            exercises: [
                Exercise(exerciseName: "Стрибки зі штангою з паузою, важкі", weight: 50, sets: 4, reps: 5),
                Exercise(exerciseName: "Румунська станова тяга", weight: 90, sets: 3, reps: 8)
            ],
            name: "Контрольне силове"
        )
        let jump = JumpRecord(
            height: 48.5,
            jump: DropJump(),
            flightTime: 0.629,
            contactTime: 0.182,
            notes: "Тумба 40 см, кома в нотатці"
        )
        let sprint = SprintRecord(
            distance: 30,
            time: 4.14,
            splits: [1.80, 2.97],
            splitDistances: [10, 20],
            startType: .blocks,
            surface: .track,
            notes: "Вітер +0.4 м/с, доріжка"
        )

        sourceContext.insert(profile)
        sourceContext.insert(customExercise)
        sourceContext.insert(template)
        sourceContext.insert(workout)
        sourceContext.insert(jump)
        sourceContext.insert(sprint)
        try sourceContext.save()

        // 1. JSON експорт -> імпорт у чистий контейнер
        let jsonData = try LocalBackupService.exportJSONData(from: sourceContext)
        let jsonTargetContainer = try makeInMemoryContainer()
        let jsonTargetContext = jsonTargetContainer.mainContext

        let jsonSummary = try LocalBackupService.importData(jsonData, into: jsonTargetContext)
        #expect(jsonSummary.profileUpdated == true)
        #expect(jsonSummary.customExercisesImported == 1)
        #expect(jsonSummary.templatesImported == 1)
        #expect(jsonSummary.workoutsImported == 1)
        #expect(jsonSummary.jumpsImported == 1)
        #expect(jsonSummary.sprintsImported == 1)
        #expect(jsonSummary.duplicatesSkipped == 0)

        // Повторний імпорт того ж JSON не створює жодного дубліката
        let repeatJSONSummary = try LocalBackupService.importData(jsonData, into: jsonTargetContext)
        #expect(repeatJSONSummary.totalImportedItems == 0)
        #expect(repeatJSONSummary.duplicatesSkipped == 5)

        // 2. CSV експорт (із комами та лапками в полях) -> імпорт у чистий контейнер
        let csvData = try LocalBackupService.exportCSVData(from: sourceContext)
        let csvTargetContainer = try makeInMemoryContainer()
        let csvTargetContext = csvTargetContainer.mainContext

        let csvSummary = try LocalBackupService.importData(csvData, into: csvTargetContext)
        #expect(csvSummary.profileUpdated == true)
        #expect(csvSummary.customExercisesImported == 1)
        #expect(csvSummary.templatesImported == 1)
        #expect(csvSummary.workoutsImported == 1)
        #expect(csvSummary.jumpsImported == 1)
        #expect(csvSummary.sprintsImported == 1)

        let restoredProfile = try #require(try csvTargetContext.fetch(FetchDescriptor<AthleteProfile>()).first)
        #expect(restoredProfile.name == "Петро")
        #expect(restoredProfile.heightCm == 182.0)
        #expect(restoredProfile.bodyWeightKg == 77.5)

        let restoredCustom = try #require(try csvTargetContext.fetch(FetchDescriptor<CustomExercise>()).first)
        #expect(restoredCustom.name == "Стрибки зі штангою з паузою, важкі")
        #expect(restoredCustom.category == .explosiveAndTrack)
        #expect(restoredCustom.notes == "Пауза 2 с унизу")

        let restoredJump = try #require(try csvTargetContext.fetch(FetchDescriptor<JumpRecord>()).first)
        #expect(restoredJump.contactTime == 0.182)
        #expect(restoredJump.rsi != nil)
        #expect(restoredJump.notes == "Тумба 40 см, кома в нотатці")

        let restoredSprint = try #require(try csvTargetContext.fetch(FetchDescriptor<SprintRecord>()).first)
        #expect(restoredSprint.splits == [1.80, 2.97])
        #expect(restoredSprint.splitDistances == [10, 20])
        #expect(restoredSprint.startType == .blocks)
    }

    // MARK: - Наскрізна регресійна офлайн-перевірка всіх модулів (Етап 4–5)

    @Test func endToEndOfflineRegressionCoversAllFourTabsProfileHealthKitAndBackup() async throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext
        let suiteName = "EndToEndOfflineRegression.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        // 1. Стартові дані + офлайн JSON-каталог вправ + власна вправа
        #expect(StarterDataSeeder.seedIfNeeded(in: context, userDefaults: defaults, seedKey: "e2e.seed") == true)
        #expect(ExerciseCatalog.builtInExercises.count == 53)

        let custom = try #require(
            ExerciseCatalog.addCustomExercise(
                name: "Вибухові зашагування з гирями",
                category: .explosiveAndTrack,
                existingCustomExercises: [],
                in: context
            )
        )
        let mergedCatalog = ExerciseCatalog.mergedExercises(customExercises: [custom])
        #expect(mergedCatalog.contains { $0.name == "Вибухові зашагування з гирями" && $0.isCustom })

        // 2. Профіль + HealthKit синхронізація -> розрахунок пікової потужності Sayers у стрибках
        let mockHK = MockHealthKitStore(isHealthDataAvailable: true, latestHeightCm: 184.0, latestBodyMassKg: 79.0)
        let hkService = HealthKitService(store: mockHK)
        _ = await hkService.syncAnthropometry(into: nil, in: context)

        let profile = try #require(try context.fetch(FetchDescriptor<AthleteProfile>()).first)
        #expect(profile.heightCm == 184.0)
        #expect(profile.bodyWeightKg == 79.0)

        let jumps = try context.fetch(FetchDescriptor<JumpRecord>())
        let prs = JumpAnalytics.personalRecordsByJumpID(from: jumps)
        let cmjPR = try #require(prs[CountermovementJump().id])
        #expect(cmjPR.peakPowerWatts(bodyWeightKg: 79.0) != nil)

        // 3. Спринти — порівняння двох забігів на 30 м та профіль швидкості
        let sprints30 = try context.fetch(FetchDescriptor<SprintRecord>())
            .filter { abs($0.distance - 30) < 0.01 }
            .sorted { $0.time < $1.time }
        #expect(sprints30.count == 2)
        let comparison = try #require(SprintAnalytics.compare(primary: sprints30[1], against: sprints30[0]))
        #expect(comparison.timeDelta > 0)
        let prSegments = SprintAnalytics.buildSegments(for: sprints30[0])
        #expect(!SprintAnalytics.velocityProfilePoints(for: prSegments, series: "PR").isEmpty)

        // 4. Повний локальний файловий бекап і відновлення у нову локальну БД
        let tempBackupURL = try LocalBackupService.writeTemporaryExportFile(format: .json, from: context)
        defer { try? FileManager.default.removeItem(at: tempBackupURL) }

        let backupBytes = try Data(contentsOf: tempBackupURL)
        let restoredContainer = try makeInMemoryContainer()
        let restoredSummary = try LocalBackupService.importData(backupBytes, into: restoredContainer.mainContext)
        #expect(restoredSummary.workoutsImported == 3)
        #expect(restoredSummary.templatesImported == 1)
        #expect(restoredSummary.jumpsImported == 5)
        #expect(restoredSummary.sprintsImported == 3)
        #expect(restoredSummary.customExercisesImported == 1)
        #expect(restoredSummary.profileUpdated == true)
    }

    @Test func liveWorkoutSessionStartsTimerAndHealthKitWithFunctionalStrengthDefaultAndFinishesWithoutDuplicateExport() async throws {
        let suiteName = "TrainingTracker.LiveWorkoutTest.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        #expect(WorkoutHealthActivityType.defaultType == .functionalStrengthTraining)
        #expect(WorkoutHealthActivityType.functionalStrengthTraining.title == "Функціональне силове")

        let tracker = ActiveWorkoutTracker()
        #expect(!tracker.isActive)
        #expect(tracker.selectedActivityType == .functionalStrengthTraining)
        #expect(ActiveWorkoutTracker.formatElapsedTime(0) == "00:00")
        #expect(ActiveWorkoutTracker.formatElapsedTime(725) == "12:05")
        #expect(ActiveWorkoutTracker.formatElapsedTime(3723) == "1:02:03")

        let startDate = Date(timeIntervalSince1970: 1_750_200_000)
        tracker.start(activityType: .functionalStrengthTraining, at: startDate)
        #expect(tracker.isActive)
        #expect(tracker.elapsedSeconds(at: startDate.addingTimeInterval(1500)) == 1500)

        let mockStore = MockHealthKitStore(isHealthDataAvailable: true)
        let service = HealthKitService(store: mockStore, userDefaults: defaults)

        let didStartInHealth = await service.startLiveWorkout(
            activityType: tracker.selectedActivityType,
            startDate: startDate
        )
        #expect(didStartInHealth)
        #expect(service.isLiveWorkoutRunningInHealth)
        #expect(mockStore.liveStartedActivityTypes == [.functionalStrengthTraining])

        let endDate = startDate.addingTimeInterval(2400)
        let finishedSession = try #require(tracker.stop(at: endDate))
        #expect(!tracker.isActive)
        #expect(finishedSession.durationSeconds == 2400)

        let workout = WorkoutRecord(
            exercises: [
                Exercise(exerciseName: "Присідання зі штангою на спині", weight: 100, sets: 4, reps: 5)
            ],
            date: finishedSession.startedAt,
            name: "Силова сесія"
        )

        let didFinishInHealth = await service.finishLiveWorkout(
            for: workout,
            activityType: .functionalStrengthTraining,
            startDate: finishedSession.startedAt,
            endDate: endDate
        )
        #expect(didFinishInHealth)
        #expect(!service.isLiveWorkoutRunningInHealth)
        #expect(mockStore.savedWorkoutNames == ["Силова сесія"])
        #expect(mockStore.savedWorkoutActivityTypes == [.functionalStrengthTraining])
        #expect(service.isWorkoutExported(workout))

        // Повторний ручний експорт цього ж тренування не створює дубліката
        let duplicateAttempt = await service.exportWorkout(workout)
        #expect(!duplicateAttempt)
        #expect(mockStore.savedWorkoutNames.count == 1)
    }

    @Test func sleepIntervalMergingDeduplicatesOverlappingAppleWatchAndPhoneSamples() {
        let base = Date(timeIntervalSince1970: 1_760_000_000)
        let hour: TimeInterval = 3600

        // Перекривні сегменти сну з Apple Watch та iPhone за одну ніч:
        // [00:00..04:00], [02:00..06:30], вкладений [03:00..03:30] -> разом 6.5 год
        // плюс окремий ранковий досип [07:00..08:00] -> +1.0 год = 7.5 год
        let intervals: [(start: Date, end: Date)] = [
            (base.addingTimeInterval(2 * hour), base.addingTimeInterval(6.5 * hour)),
            (base, base.addingTimeInterval(4 * hour)),
            (base.addingTimeInterval(3 * hour), base.addingTimeInterval(3.5 * hour)),
            (base.addingTimeInterval(7 * hour), base.addingTimeInterval(8 * hour)),
            (base.addingTimeInterval(5 * hour), base.addingTimeInterval(5 * hour)) // нульовий
        ]

        let mergedHours = AppleHealthStoreAdapter.mergeAndSumDurationHours(intervals)
        #expect(abs(mergedHours - 7.5) < 0.001)
        #expect(AppleHealthStoreAdapter.mergeAndSumDurationHours([]) == 0)
    }

    @Test func healthKitServiceRefreshesSleepAndRecoverySnapshotAutomaticallyAndOnDemand() async throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext
        let suiteName = "RecoverySyncTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let calendar = Calendar.current
        let now = Date()
        let today = calendar.startOfDay(for: now)
        let yesterday = try #require(calendar.date(byAdding: .day, value: -1, to: today))

        let expectedSnapshot = HealthKitRecoverySnapshot(
            dailyMetrics: [
                DailyHealthRecoveryMetrics(
                    date: yesterday,
                    sleepHours: 7.4,
                    deepAndRemHours: 2.0,
                    hrvSDNNms: 61.0,
                    restingHeartRateBpm: 54.0
                ),
                DailyHealthRecoveryMetrics(
                    date: today,
                    sleepHours: 8.1,
                    deepAndRemHours: 2.5,
                    hrvSDNNms: 66.0,
                    restingHeartRateBpm: 52.0
                )
            ],
            baselineHRVms: 58.0,
            baselineRestingHRBpm: 55.0,
            fetchedAt: now
        )

        let mockStore = MockHealthKitStore(
            isHealthDataAvailable: true,
            latestHeightCm: 183.0,
            latestBodyMassKg: 79.0,
            recoverySnapshot: expectedSnapshot
        )
        let service = HealthKitService(store: mockStore, userDefaults: defaults)

        _ = await service.connectAndEnableAutoSync(existingProfile: nil, in: context, now: now)
        #expect(mockStore.fetchRecoverySnapshotCallCount == 1)
        #expect(service.recoverySnapshot?.latestSleepHours == 8.1)
        #expect(service.recoverySnapshot?.latestHRVms == 66.0)
        #expect(service.recoverySnapshot?.latestRestingHRBpm == 52.0)

        let manualSnapshot = await service.refreshRecoveryMetrics(
            days: 7,
            requestAuthorizationIfNeeded: true,
            now: now
        )
        #expect(manualSnapshot == expectedSnapshot)
        #expect(mockStore.fetchRecoverySnapshotCallCount == 2)
    }

    @Test func readinessAssessmentCombinesSleepHRVRestingHRCNSAndLoadWithGracefulOfflineFallback() throws {
        let calendar = Calendar.current
        let now = Date()
        let today = calendar.startOfDay(for: now)
        let day: TimeInterval = 86_400

        // 1) Висока готовність: якісний сон 8.2 год, висока ВСР, низька ЧСС спокою та позитивний CMJ
        var optimalMetrics: [DailyHealthRecoveryMetrics] = []
        for offset in (-6)...0 {
            let d = try #require(calendar.date(byAdding: .day, value: offset, to: today))
            optimalMetrics.append(
                DailyHealthRecoveryMetrics(
                    date: d,
                    sleepHours: 8.2,
                    deepAndRemHours: 2.5,
                    hrvSDNNms: 70.0,
                    restingHeartRateBpm: 50.0
                )
            )
        }
        let optimalRecovery = HealthKitRecoverySnapshot(
            dailyMetrics: optimalMetrics,
            baselineHRVms: 58.0,
            baselineRestingHRBpm: 55.0,
            fetchedAt: now
        )
        let freshJumps = [
            JumpRecord(date: today.addingTimeInterval(-10 * day), height: 50.0, type: .contermovementJump),
            JumpRecord(date: today.addingTimeInterval(-5 * day), height: 50.0, type: .contermovementJump),
            JumpRecord(date: today.addingTimeInterval(3600), height: 53.0, type: .contermovementJump)
        ]

        let highAssessment = StatusAnalytics.readinessAssessment(
            workouts: [],
            jumps: freshJumps,
            sprints: [],
            recoverySnapshot: optimalRecovery,
            days: 7,
            now: now,
            calendar: calendar
        )
        #expect(highAssessment.dailyPoints.count == 7)
        #expect(highAssessment.hasHealthKitRecoveryData)
        #expect(highAssessment.hasSleepSeries)
        #expect(highAssessment.overallScore >= 85)
        #expect(highAssessment.level == .high)

        // 2) Виснаження: недосип 4.3 год, просідання ВСР, підвищена ЧСС спокою, спад CMJ і щільне навантаження за 72 год
        let strainedMetrics = [
            DailyHealthRecoveryMetrics(
                date: today,
                sleepHours: 4.3,
                deepAndRemHours: 0.6,
                hrvSDNNms: 36.0,
                restingHeartRateBpm: 67.0
            )
        ]
        let strainedRecovery = HealthKitRecoverySnapshot(
            dailyMetrics: strainedMetrics,
            baselineHRVms: 58.0,
            baselineRestingHRBpm: 55.0,
            fetchedAt: now
        )
        let fatiguedJumps = [
            JumpRecord(date: today.addingTimeInterval(-8 * day), height: 52.0, type: .contermovementJump),
            JumpRecord(date: today.addingTimeInterval(-2 * day), height: 52.0, type: .contermovementJump),
            JumpRecord(date: today.addingTimeInterval(3600), height: 45.0, type: .contermovementJump)
        ]
        let heavyWorkouts = (1...3).map { offset in
            WorkoutRecord(
                exercises: [Exercise(exerciseName: "Присідання зі штангою на спині", weight: 130, sets: 5, reps: 5)],
                date: today.addingTimeInterval(-Double(offset) * day + 3600),
                name: "Важке силове \(offset)"
            )
        }
        let heavySprints = [
            SprintRecord(date: today.addingTimeInterval(-1 * day + 7200), distance: 60, time: 7.40),
            SprintRecord(date: today.addingTimeInterval(-2 * day + 7200), distance: 60, time: 7.45)
        ]

        let fatiguedAssessment = StatusAnalytics.readinessAssessment(
            workouts: heavyWorkouts,
            jumps: fatiguedJumps,
            sprints: heavySprints,
            recoverySnapshot: strainedRecovery,
            days: 7,
            now: now,
            calendar: calendar
        )
        #expect(fatiguedAssessment.overallScore < 55)
        #expect(fatiguedAssessment.level == .reduced || fatiguedAssessment.level == .low)

        // 3) Офлайн без Apple Health (recoverySnapshot == nil) все одно будує 7-денний ряд без штрафу за відсутні сенсори
        let offlineAssessment = StatusAnalytics.readinessAssessment(
            workouts: [],
            jumps: freshJumps,
            sprints: [],
            recoverySnapshot: nil,
            days: 7,
            now: now,
            calendar: calendar
        )
        #expect(offlineAssessment.dailyPoints.count == 7)
        #expect(!offlineAssessment.hasHealthKitRecoveryData)
        #expect(offlineAssessment.sleepComponentScore == nil)
        #expect(offlineAssessment.recoveryComponentScore == nil)
        #expect(offlineAssessment.overallScore >= 80)
    }

    @Test func connectAndRefreshRecoveryWorksAfterDecliningOnboardingOrSystemHealthPrompt() async throws {
        let container = try makeInMemoryContainer()
        let context = container.mainContext
        let suiteName = "RecoveryAfterDeclineTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let now = Date()
        let today = Calendar.current.startOfDay(for: now)

        // Сценарій А: користувач спочатку відхилив онбординг у додатку («Вводити дані вручну»),
        // а потім натиснув «Підтягнути сон і відновлення з Apple Здоров'я» і надав доступ у системному вікні
        let populatedSnapshot = HealthKitRecoverySnapshot(
            dailyMetrics: [
                DailyHealthRecoveryMetrics(
                    date: today,
                    sleepHours: 7.8,
                    deepAndRemHours: 2.2,
                    hrvSDNNms: 63.0,
                    restingHeartRateBpm: 53.0
                )
            ],
            baselineHRVms: 59.0,
            baselineRestingHRBpm: 55.0,
            fetchedAt: now
        )
        let storeA = MockHealthKitStore(
            isHealthDataAvailable: true,
            latestHeightCm: 182.0,
            latestBodyMassKg: 78.0,
            recoverySnapshot: populatedSnapshot
        )
        storeA.shouldPromptForAuthorization = true

        let serviceA = HealthKitService(store: storeA, userDefaults: defaults)
        serviceA.skipOnboarding()
        #expect(!serviceA.isAutoSyncEnabled)

        let syncedA = await serviceA.connectAndRefreshRecovery(existingProfile: nil, in: context, now: now)
        #expect(serviceA.isAutoSyncEnabled)
        #expect(syncedA?.hasAnyData == true)
        #expect(!serviceA.recoveryRequiresSettingsRedirect)
        #expect(serviceA.recoveryStatusMessage == nil)
        let profileA = try #require(try context.fetch(FetchDescriptor<AthleteProfile>()).first)
        #expect(profileA.bodyWeightKg == 78.0)

        // Сценарій Б: користувач раніше натиснув «Не дозволяти» у системному вікні iOS (shouldRequestAuthorization == false),
        // тому повторний запит повертає порожній результат і має показати підказку з переходом у додаток «Здоров'я»
        let storeB = MockHealthKitStore(
            isHealthDataAvailable: true,
            latestHeightCm: nil,
            latestBodyMassKg: nil,
            recoverySnapshot: .empty(now: now)
        )
        storeB.shouldPromptForAuthorization = false

        let serviceB = HealthKitService(store: storeB, userDefaults: defaults)
        _ = await serviceB.connectAndRefreshRecovery(existingProfile: profileA, in: context, now: now)
        #expect(serviceB.isAutoSyncEnabled)
        #expect(serviceB.recoveryRequiresSettingsRedirect)
        #expect(serviceB.recoveryStatusMessage != nil)

        // Коли користувач увімкнув доступ у додатку «Здоров'я» і повернувся у застосунок — дані підтягуються і попередження зникає
        storeB.recoverySnapshot = populatedSnapshot
        _ = await serviceB.refreshAnthropometryIfAutoSyncEnabled(in: context, now: now)
        #expect(serviceB.recoverySnapshot?.hasAnyData == true)
        #expect(!serviceB.recoveryRequiresSettingsRedirect)
        #expect(serviceB.recoveryStatusMessage == nil)
    }
}

@MainActor
private final class MockHealthKitStore: HealthKitStoreProtocol {
    var isHealthDataAvailable: Bool
    var shouldPromptForAuthorization: Bool = true
    var latestBodyMassKg: Double?
    var latestHeightCm: Double?

    var authorizationRequestCount = 0
    var savedWeightsKg: [Double] = []
    var savedHeightsCm: [Double] = []
    var savedWorkoutNames: [String] = []
    var savedWorkoutActivityTypes: [WorkoutHealthActivityType] = []
    var liveStartedActivityTypes: [WorkoutHealthActivityType] = []
    var liveDiscardedCount = 0
    var recoverySnapshot: HealthKitRecoverySnapshot?
    var fetchRecoverySnapshotCallCount = 0

    init(
        isHealthDataAvailable: Bool,
        latestHeightCm: Double? = nil,
        latestBodyMassKg: Double? = nil,
        recoverySnapshot: HealthKitRecoverySnapshot? = nil
    ) {
        self.isHealthDataAvailable = isHealthDataAvailable
        self.latestHeightCm = latestHeightCm
        self.latestBodyMassKg = latestBodyMassKg
        self.recoverySnapshot = recoverySnapshot
    }

    func shouldRequestAuthorization() async -> Bool {
        shouldPromptForAuthorization
    }

    func requestAuthorization() async throws {
        authorizationRequestCount += 1
        shouldPromptForAuthorization = false
    }

    func fetchLatestBodyMassKg() async throws -> Double? {
        latestBodyMassKg
    }

    func fetchLatestHeightCm() async throws -> Double? {
        latestHeightCm
    }

    func saveBodyMassKg(_ kilograms: Double, date: Date) async throws {
        savedWeightsKg.append(kilograms)
    }

    func saveHeightCm(_ centimeters: Double, date: Date) async throws {
        savedHeightsCm.append(centimeters)
    }

    func saveStrengthWorkout(
        name: String,
        activityType: WorkoutHealthActivityType,
        startDate: Date,
        durationSeconds: TimeInterval,
        totalVolumeKg: Double,
        exerciseCount: Int
    ) async throws {
        savedWorkoutNames.append(name)
        savedWorkoutActivityTypes.append(activityType)
    }

    func beginLiveWorkout(
        activityType: WorkoutHealthActivityType,
        startDate: Date
    ) async throws {
        liveStartedActivityTypes.append(activityType)
    }

    func finishLiveWorkout(
        name: String,
        activityType: WorkoutHealthActivityType,
        startDate: Date,
        endDate: Date,
        totalVolumeKg: Double,
        exerciseCount: Int
    ) async throws {
        savedWorkoutNames.append(name)
        savedWorkoutActivityTypes.append(activityType)
    }

    func discardLiveWorkout() {
        liveDiscardedCount += 1
    }

    func fetchRecoverySnapshot(days: Int, now: Date) async throws -> HealthKitRecoverySnapshot {
        fetchRecoverySnapshotCallCount += 1
        return recoverySnapshot ?? .empty(now: now)
    }
}

private enum PreStage35AthleteProfileSchema: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(2, 0, 0) }
    static var models: [any PersistentModel.Type] { [AthleteProfile.self] }

    @Model
    final class AthleteProfile {
        var id: UUID = UUID()
        var bodyWeightKg: Double?
        var updatedAt: Date = Date()

        init(
            id: UUID = UUID(),
            bodyWeightKg: Double? = nil,
            updatedAt: Date = Date()
        ) {
            self.id = id
            self.bodyWeightKg = bodyWeightKg
            self.updatedAt = updatedAt
        }
    }
}
