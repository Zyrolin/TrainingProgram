import Foundation
import Observation
import SwiftData

@MainActor
@Observable
final class HealthKitService {
    nonisolated static let exportedWorkoutsDefaultsKey = "TrainingTracker.healthKitExportedWorkoutIDs.v1"
    nonisolated static let onboardingCompletedDefaultsKey = "TrainingTracker.healthKitOnboardingCompleted.v1"
    nonisolated static let autoSyncEnabledDefaultsKey = "TrainingTracker.healthKitAutoSyncEnabled.v1"

    private let store: any HealthKitStoreProtocol
    private let userDefaults: UserDefaults

    var isSyncing: Bool = false
    var statusMessage: String?
    var isErrorStatus: Bool = false
    var hasCompletedOnboarding: Bool
    var isAutoSyncEnabled: Bool
    private(set) var isLiveWorkoutRunningInHealth: Bool = false
    private(set) var recoverySnapshot: HealthKitRecoverySnapshot?
    var recoveryStatusMessage: String?
    var recoveryRequiresSettingsRedirect: Bool = false

    init(
        store: (any HealthKitStoreProtocol)? = nil,
        userDefaults: UserDefaults = .standard
    ) {
        let resolvedStore = store ?? AppleHealthStoreAdapter()
        self.store = resolvedStore
        self.userDefaults = userDefaults
        self.hasCompletedOnboarding = userDefaults.bool(forKey: Self.onboardingCompletedDefaultsKey)
        self.isAutoSyncEnabled = userDefaults.bool(forKey: Self.autoSyncEnabledDefaultsKey)
    }

    var isAvailable: Bool {
        store.isHealthDataAvailable
    }

    /// Чи потрібно показати одноразову пропозицію підключити Apple Здоров'я під час першого запуску.
    var shouldPresentOnboarding: Bool {
        store.isHealthDataAvailable && !hasCompletedOnboarding
    }

    /// Підключає Apple Здоров'я під час онбордингу (або увімкнення автосинхронізації) та одразу підтягує зріст і вагу.
    @discardableResult
    func connectAndEnableAutoSync(
        existingProfile: AthleteProfile?,
        in modelContext: ModelContext,
        now: Date = Date()
    ) async -> HealthKitAnthropometrySnapshot? {
        markOnboardingCompleted()

        guard store.isHealthDataAvailable else {
            persistAutoSyncEnabled(false)
            statusMessage = "Apple Здоров'я недоступне на цьому пристрої. Введіть дані профілю вручну."
            isErrorStatus = true
            return nil
        }

        persistAutoSyncEnabled(true)
        let snapshot = await syncAnthropometry(
            into: existingProfile,
            in: modelContext,
            now: now
        )
        if isErrorStatus {
            persistAutoSyncEnabled(false)
        } else {
            _ = await refreshRecoveryMetrics(now: now)
        }
        return snapshot
    }

    /// Фіксує відмову від онбордингу Apple Здоров'я, залишаючи ручне редагування профілю без повторних запитів.
    func skipOnboarding() {
        markOnboardingCompleted()
        persistAutoSyncEnabled(false)
        isErrorStatus = false
        statusMessage = nil
        recoveryStatusMessage = nil
        recoveryRequiresSettingsRedirect = false
    }

    /// Вмикає або вимикає автоматичне підтягування зросту й ваги з Apple Здоров'я.
    func setAutoSyncEnabled(
        _ enabled: Bool,
        existingProfile: AthleteProfile?,
        in modelContext: ModelContext,
        now: Date = Date()
    ) async {
        markOnboardingCompleted()
        if enabled {
            _ = await connectAndEnableAutoSync(
                existingProfile: existingProfile,
                in: modelContext,
                now: now
            )
        } else {
            persistAutoSyncEnabled(false)
            isErrorStatus = false
            statusMessage = "Автосинхронізацію вимкнено. Зріст і вагу можна редагувати вручну."
            recoveryStatusMessage = nil
            recoveryRequiresSettingsRedirect = false
        }
    }

    /// Автоматично оновлює зріст і вагу у профілі при запуску або поверненні в додаток, якщо автосинхронізація увімкнена.
    @discardableResult
    func refreshAnthropometryIfAutoSyncEnabled(
        in modelContext: ModelContext,
        now: Date = Date()
    ) async -> HealthKitAnthropometrySnapshot? {
        guard isAutoSyncEnabled, store.isHealthDataAvailable, !isSyncing else {
            return nil
        }
        let existingProfile = (try? modelContext.fetch(FetchDescriptor<AthleteProfile>()))?.first
        let snapshot = await syncAnthropometry(
            into: existingProfile,
            in: modelContext,
            quietWhenEmpty: true,
            now: now
        )
        _ = await refreshRecoveryMetrics(now: now)
        return snapshot
    }

    /// Підключає Apple Здоров'я з вкладки «Стан» (навіть якщо онбординг або системний запит раніше було відхилено),
    /// вмикає автосинхронізацію, підтягує антропометрію та оновлює дані сну і відновлення.
    @discardableResult
    func connectAndRefreshRecovery(
        existingProfile: AthleteProfile?,
        in modelContext: ModelContext,
        now: Date = Date()
    ) async -> HealthKitRecoverySnapshot? {
        markOnboardingCompleted()

        guard store.isHealthDataAvailable else {
            persistAutoSyncEnabled(false)
            recoveryRequiresSettingsRedirect = false
            recoveryStatusMessage = "Apple Здоров'я недоступне на цьому пристрої."
            return nil
        }

        let willShowSystemPrompt = await store.shouldRequestAuthorization()
        persistAutoSyncEnabled(true)

        let anthropometry = await syncAnthropometry(
            into: existingProfile,
            in: modelContext,
            quietWhenEmpty: true,
            now: now
        )
        if isErrorStatus {
            persistAutoSyncEnabled(false)
            recoveryRequiresSettingsRedirect = false
            recoveryStatusMessage = statusMessage
            return nil
        }

        let recovery = await refreshRecoveryMetrics(
            days: 7,
            requestAuthorizationIfNeeded: false,
            now: now
        )

        if recovery?.hasAnyData == true {
            recoveryStatusMessage = nil
            recoveryRequiresSettingsRedirect = false
        } else if !willShowSystemPrompt {
            recoveryRequiresSettingsRedirect = true
            if anthropometry?.hasAnyValue == true {
                recoveryStatusMessage = "Зріст і вага доступні, але даних сну чи ВСР за 7 днів немає. Якщо читання сну було вимкнено, увімкніть його в додатку «Здоров'я» (Профіль → Програми → Training tracker)."
            } else {
                recoveryStatusMessage = "Якщо ви раніше відхилили доступ до Apple Здоров'я, iOS не показує вікно дозволів повторно. Увімкніть читання даних у додатку «Здоров'я» (Профіль → Програми → Training tracker)."
            }
        } else {
            recoveryRequiresSettingsRedirect = false
            recoveryStatusMessage = "Apple Здоров'я підключено, але записів сну чи ВСР за останні 7 днів не знайдено (якщо ви не надали дозвіл у системному вікні, увімкніть його в додатку «Здоров'я»)."
        }

        return recovery
    }

    /// Оновлює 7-денний знімок сну та відновлення (ВСР / ЧСС спокою) з Apple Здоров'я для діаграми готовності на вкладці «Стан».
    @discardableResult
    func refreshRecoveryMetrics(
        days: Int = 7,
        requestAuthorizationIfNeeded: Bool = false,
        now: Date = Date()
    ) async -> HealthKitRecoverySnapshot? {
        guard store.isHealthDataAvailable else {
            return nil
        }

        if requestAuthorizationIfNeeded {
            isSyncing = true
        }
        defer {
            if requestAuthorizationIfNeeded {
                isSyncing = false
            }
        }

        do {
            if requestAuthorizationIfNeeded {
                markOnboardingCompleted()
                try await store.requestAuthorization()
            }
            let snapshot = try await store.fetchRecoverySnapshot(days: days, now: now)
            self.recoverySnapshot = snapshot
            if snapshot.hasAnyData {
                self.recoveryStatusMessage = nil
                self.recoveryRequiresSettingsRedirect = false
            }
            return snapshot
        } catch {
            if requestAuthorizationIfNeeded {
                statusMessage = "Не вдалося отримати дані сну та відновлення: \(error.localizedDescription)"
                recoveryStatusMessage = statusMessage
                isErrorStatus = true
            }
            return nil
        }
    }

    /// Підтягує останні значення зросту (см) та ваги (кг) із локального Apple Health у `AthleteProfile`.
    @discardableResult
    func syncAnthropometry(
        into existingProfile: AthleteProfile?,
        in modelContext: ModelContext,
        quietWhenEmpty: Bool = false,
        now: Date = Date()
    ) async -> HealthKitAnthropometrySnapshot? {
        guard store.isHealthDataAvailable else {
            statusMessage = "Apple Здоров'я недоступне на цьому пристрої. Введіть дані профілю вручну."
            isErrorStatus = true
            return nil
        }

        isSyncing = true
        defer { isSyncing = false }

        do {
            try await store.requestAuthorization()
            async let latestHeight = store.fetchLatestHeightCm()
            async let latestWeight = store.fetchLatestBodyMassKg()
            let (heightCm, bodyWeightKg) = try await (latestHeight, latestWeight)

            let snapshot = HealthKitAnthropometrySnapshot(
                heightCm: heightCm,
                bodyWeightKg: bodyWeightKg,
                fetchedAt: now
            )

            guard snapshot.hasAnyValue else {
                if !quietWhenEmpty {
                    statusMessage = "В Apple Здоров'ї немає записів зросту чи ваги (або доступ не надано). Можна ввести їх вручну."
                }
                isErrorStatus = false
                return snapshot
            }

            if let existing = existingProfile {
                if let heightCm {
                    existing.heightCm = heightCm
                }
                if let bodyWeightKg {
                    existing.bodyWeightKg = bodyWeightKg
                }
                existing.updatedAt = now
            } else {
                let created = AthleteProfile(
                    name: nil,
                    heightCm: heightCm,
                    bodyWeightKg: bodyWeightKg,
                    updatedAt: now
                )
                modelContext.insert(created)
            }

            try? modelContext.save()
            statusMessage = "Зріст і вагу синхронізовано з Apple Здоров'ям."
            isErrorStatus = false
            return snapshot
        } catch {
            statusMessage = "Не вдалося підключитися до Apple Здоров'я: \(error.localizedDescription)"
            isErrorStatus = true
            return nil
        }
    }

    /// Записує оновлені вручну зріст та/або вагу атлета в локальне сховище Apple Health.
    @discardableResult
    func pushProfileMeasurementsToHealthKit(
        heightCm: Double?,
        bodyWeightKg: Double?,
        date: Date = Date()
    ) async -> Bool {
        guard store.isHealthDataAvailable else {
            statusMessage = "Apple Здоров'я недоступне на цьому пристрої."
            isErrorStatus = true
            return false
        }
        guard heightCm != nil || bodyWeightKg != nil else {
            return false
        }

        isSyncing = true
        defer { isSyncing = false }

        do {
            try await store.requestAuthorization()
            if let heightCm, heightCm > 0 {
                try await store.saveHeightCm(heightCm, date: date)
            }
            if let bodyWeightKg, bodyWeightKg > 0 {
                try await store.saveBodyMassKg(bodyWeightKg, date: date)
            }
            statusMessage = "Показники профілю збережено в Apple Здоров'я."
            isErrorStatus = false
            return true
        } catch {
            statusMessage = "Не вдалося записати дані в Apple Здоров'я: \(error.localizedDescription)"
            isErrorStatus = true
            return false
        }
    }

    /// Запускає живе тренування в Apple Health з обраним типом активності (за замовчуванням — функціональне силове).
    @discardableResult
    func startLiveWorkout(
        activityType: WorkoutHealthActivityType = .defaultType,
        startDate: Date = Date()
    ) async -> Bool {
        guard store.isHealthDataAvailable else {
            isLiveWorkoutRunningInHealth = false
            return false
        }

        do {
            try await store.requestAuthorization()
            try await store.beginLiveWorkout(
                activityType: activityType,
                startDate: startDate
            )
            isLiveWorkoutRunningInHealth = true
            isErrorStatus = false
            statusMessage = nil
            return true
        } catch {
            isLiveWorkoutRunningInHealth = false
            statusMessage = "Таймер працює локально (Apple Здоров'я: \(error.localizedDescription))"
            isErrorStatus = true
            return false
        }
    }

    /// Завершує живе тренування в Apple Health і позначає збережений `WorkoutRecord` як експортований без дублікатів.
    @discardableResult
    func finishLiveWorkout(
        for workout: WorkoutRecord,
        activityType: WorkoutHealthActivityType = .defaultType,
        startDate: Date,
        endDate: Date = Date(),
        userDefaults overrideDefaults: UserDefaults? = nil,
        exportedKey: String = exportedWorkoutsDefaultsKey
    ) async -> Bool {
        defer { isLiveWorkoutRunningInHealth = false }

        guard store.isHealthDataAvailable else {
            return false
        }

        let defaults = overrideDefaults ?? self.userDefaults
        var exportedIDs = Set(defaults.stringArray(forKey: exportedKey) ?? [])
        let workoutKey = workout.id.uuidString

        isSyncing = true
        defer { isSyncing = false }

        do {
            try await store.requestAuthorization()
            try await store.finishLiveWorkout(
                name: workout.name,
                activityType: activityType,
                startDate: startDate,
                endDate: endDate,
                totalVolumeKg: workout.totalWeight,
                exerciseCount: workout.exercises.count
            )
            exportedIDs.insert(workoutKey)
            defaults.set(Array(exportedIDs).sorted(), forKey: exportedKey)
            statusMessage = "Тренування збережено в Apple Здоров'я."
            isErrorStatus = false
            return true
        } catch {
            statusMessage = "Не вдалося завершити запис в Apple Здоров'я: \(error.localizedDescription)"
            isErrorStatus = true
            return false
        }
    }

    /// Скасовує активну сесію тренування в Apple Health без збереження.
    func cancelLiveWorkout() {
        store.discardLiveWorkout()
        isLiveWorkoutRunningInHealth = false
    }

    /// Орієнтовна тривалість силового тренування в секундах на основі кількості робочих підходів.
    static func estimatedWorkoutDurationSeconds(for workout: WorkoutRecord) -> TimeInterval {
        let totalSets = workout.exercises.reduce(0) { $0 + max(1, $1.sets) }
        return max(20 * 60, Double(totalSets) * 150)
    }

    /// Перевіряє, чи було конкретне тренування вже експортоване в Apple Здоров'я.
    func isWorkoutExported(
        _ workout: WorkoutRecord,
        userDefaults overrideDefaults: UserDefaults? = nil,
        exportedKey: String = exportedWorkoutsDefaultsKey
    ) -> Bool {
        let defaults = overrideDefaults ?? self.userDefaults
        let exportedIDs = Set(defaults.stringArray(forKey: exportedKey) ?? [])
        return exportedIDs.contains(workout.id.uuidString)
    }

    /// Зберігає одне силове тренування в Apple Health (із захистом від дублювання за `workout.id`).
    @discardableResult
    func exportWorkout(
        _ workout: WorkoutRecord,
        activityType: WorkoutHealthActivityType = .defaultType,
        durationSeconds: TimeInterval? = nil,
        userDefaults overrideDefaults: UserDefaults? = nil,
        exportedKey: String = exportedWorkoutsDefaultsKey
    ) async -> Bool {
        guard store.isHealthDataAvailable else {
            statusMessage = "Apple Здоров'я недоступне на цьому пристрої."
            isErrorStatus = true
            return false
        }

        let defaults = overrideDefaults ?? self.userDefaults
        var exportedIDs = Set(defaults.stringArray(forKey: exportedKey) ?? [])
        let workoutKey = workout.id.uuidString
        if exportedIDs.contains(workoutKey) {
            statusMessage = "Це тренування вже збережене в Apple Здоров'ї."
            isErrorStatus = false
            return false
        }

        isSyncing = true
        defer { isSyncing = false }

        do {
            try await store.requestAuthorization()
            try await store.saveStrengthWorkout(
                name: workout.name,
                activityType: activityType,
                startDate: workout.date,
                durationSeconds: durationSeconds ?? Self.estimatedWorkoutDurationSeconds(for: workout),
                totalVolumeKg: workout.totalWeight,
                exerciseCount: workout.exercises.count
            )
            exportedIDs.insert(workoutKey)
            defaults.set(Array(exportedIDs).sorted(), forKey: exportedKey)
            statusMessage = "Тренування збережено в Apple Здоров'я."
            isErrorStatus = false
            return true
        } catch {
            statusMessage = "Не вдалося зберегти тренування в Apple Здоров'я: \(error.localizedDescription)"
            isErrorStatus = true
            return false
        }
    }

    /// Експортує всі ще не синхронізовані силові тренування в Apple Health і повертає кількість доданих записів.
    @discardableResult
    func exportWorkouts(
        _ workouts: [WorkoutRecord],
        activityType: WorkoutHealthActivityType = .defaultType,
        userDefaults overrideDefaults: UserDefaults? = nil,
        exportedKey: String = exportedWorkoutsDefaultsKey
    ) async -> Int {
        guard store.isHealthDataAvailable else {
            statusMessage = "Apple Здоров'я недоступне на цьому пристрої."
            isErrorStatus = true
            return 0
        }

        let defaults = overrideDefaults ?? self.userDefaults
        var exportedIDs = Set(defaults.stringArray(forKey: exportedKey) ?? [])
        let pending = workouts
            .sorted { $0.date < $1.date }
            .filter { !exportedIDs.contains($0.id.uuidString) }

        guard !pending.isEmpty else {
            statusMessage = workouts.isEmpty
                ? "Немає силових тренувань для експорту."
                : "Усі тренування вже синхронізовані з Apple Здоров'ям."
            isErrorStatus = false
            return 0
        }

        isSyncing = true
        defer { isSyncing = false }

        do {
            try await store.requestAuthorization()
            var newlyExported = 0
            for workout in pending {
                try await store.saveStrengthWorkout(
                    name: workout.name,
                    activityType: activityType,
                    startDate: workout.date,
                    durationSeconds: Self.estimatedWorkoutDurationSeconds(for: workout),
                    totalVolumeKg: workout.totalWeight,
                    exerciseCount: workout.exercises.count
                )
                exportedIDs.insert(workout.id.uuidString)
                newlyExported += 1
            }
            defaults.set(Array(exportedIDs).sorted(), forKey: exportedKey)
            statusMessage = "Експортовано тренувань в Apple Здоров'я: \(newlyExported)."
            isErrorStatus = false
            return newlyExported
        } catch {
            defaults.set(Array(exportedIDs).sorted(), forKey: exportedKey)
            statusMessage = "Помилка експорту тренувань в Apple Здоров'я: \(error.localizedDescription)"
            isErrorStatus = true
            return 0
        }
    }

    private func markOnboardingCompleted() {
        hasCompletedOnboarding = true
        userDefaults.set(true, forKey: Self.onboardingCompletedDefaultsKey)
    }

    private func persistAutoSyncEnabled(_ enabled: Bool) {
        isAutoSyncEnabled = enabled
        userDefaults.set(enabled, forKey: Self.autoSyncEnabledDefaultsKey)
    }
}
