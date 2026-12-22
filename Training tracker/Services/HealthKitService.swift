import Foundation
import Observation
import SwiftData

@MainActor
@Observable
final class HealthKitService {
    static let exportedWorkoutsDefaultsKey = "TrainingTracker.healthKitExportedWorkoutIDs.v1"
    static let autoSaveWorkoutsDefaultsKey = "TrainingTracker.autoSaveWorkoutsToHealthKit.v1"

    private let store: any HealthKitStoreProtocol

    var isSyncing: Bool = false
    var statusMessage: String?
    var isErrorStatus: Bool = false

    init(store: (any HealthKitStoreProtocol)? = nil) {
        self.store = store ?? AppleHealthStoreAdapter()
    }

    var isAvailable: Bool {
        store.isHealthDataAvailable
    }

    /// Підтягує останні значення зросту (см) та ваги (кг) із локального Apple Health у `AthleteProfile`.
    /// Якщо HealthKit недоступний або не містить записів, зберігає наявні дані користувача для ручного редагування.
    @discardableResult
    func syncAnthropometry(
        into existingProfile: AthleteProfile?,
        in modelContext: ModelContext,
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
                statusMessage = "В Apple Здоров'ї немає записів зросту чи ваги (або доступ не надано). Можна ввести їх вручну."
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
            statusMessage = "Антропометрію синхронізовано з Apple Здоров'ям."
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

    /// Орієнтовна тривалість силового тренування в секундах на основі кількості робочих підходів.
    static func estimatedWorkoutDurationSeconds(for workout: WorkoutRecord) -> TimeInterval {
        let totalSets = workout.exercises.reduce(0) { $0 + max(1, $1.sets) }
        return max(20 * 60, Double(totalSets) * 150)
    }

    /// Зберігає одне силове тренування в Apple Health (із захистом від дублювання за `workout.id`).
    @discardableResult
    func exportWorkout(
        _ workout: WorkoutRecord,
        userDefaults: UserDefaults = .standard,
        exportedKey: String = exportedWorkoutsDefaultsKey
    ) async -> Bool {
        guard store.isHealthDataAvailable else {
            statusMessage = "Apple Здоров'я недоступне на цьому пристрої."
            isErrorStatus = true
            return false
        }

        var exportedIDs = Set(userDefaults.stringArray(forKey: exportedKey) ?? [])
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
                startDate: workout.date,
                durationSeconds: Self.estimatedWorkoutDurationSeconds(for: workout),
                totalVolumeKg: workout.totalWeight,
                exerciseCount: workout.exercises.count
            )
            exportedIDs.insert(workoutKey)
            userDefaults.set(Array(exportedIDs).sorted(), forKey: exportedKey)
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
        userDefaults: UserDefaults = .standard,
        exportedKey: String = exportedWorkoutsDefaultsKey
    ) async -> Int {
        guard store.isHealthDataAvailable else {
            statusMessage = "Apple Здоров'я недоступне на цьому пристрої."
            isErrorStatus = true
            return 0
        }

        var exportedIDs = Set(userDefaults.stringArray(forKey: exportedKey) ?? [])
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
                    startDate: workout.date,
                    durationSeconds: Self.estimatedWorkoutDurationSeconds(for: workout),
                    totalVolumeKg: workout.totalWeight,
                    exerciseCount: workout.exercises.count
                )
                exportedIDs.insert(workout.id.uuidString)
                newlyExported += 1
            }
            userDefaults.set(Array(exportedIDs).sorted(), forKey: exportedKey)
            statusMessage = "Експортовано тренувань в Apple Здоров'я: \(newlyExported)."
            isErrorStatus = false
            return newlyExported
        } catch {
            userDefaults.set(Array(exportedIDs).sorted(), forKey: exportedKey)
            statusMessage = "Помилка експорту тренувань в Apple Здоров'я: \(error.localizedDescription)"
            isErrorStatus = true
            return 0
        }
    }
}
