import Foundation
import Observation
#if canImport(WatchKit)
import WatchKit
#endif

@MainActor
@Observable
final class WatchWorkoutStore {
    nonisolated static let cachedSnapshotDefaultsKey = "TrainingTrackerWatch.cachedSnapshot.v1"

    private let sessionClient: WatchSessionClient
    private let userDefaults: UserDefaults

    private(set) var snapshot: WatchActiveWorkoutSnapshot
    private(set) var isStandaloneSession: Bool = false
    private(set) var isPhoneReachable: Bool = false

    init(
        sessionClient: WatchSessionClient? = nil,
        userDefaults: UserDefaults = .standard
    ) {
        let resolvedClient = sessionClient ?? WatchSessionClient()
        self.sessionClient = resolvedClient
        self.userDefaults = userDefaults

        if let data = userDefaults.data(forKey: Self.cachedSnapshotDefaultsKey),
           let decoded = try? JSONDecoder().decode(WatchActiveWorkoutSnapshot.self, from: data) {
            self.snapshot = decoded
        } else {
            self.snapshot = .empty()
        }

        self.sessionClient.onSnapshotDataReceived = { [weak self] data in
            self?.applyIncomingSnapshotData(data)
        }
        self.sessionClient.onReachabilityChanged = { [weak self] reachable in
            self?.isPhoneReachable = reachable
        }
    }

    func activate() {
        sessionClient.activate()
        isPhoneReachable = sessionClient.isPhoneReachable
    }

    func requestRefreshFromPhone() {
        sessionClient.sendCommand(.requestSnapshot())
    }

    func toggleSetCompletion(exerciseID: UUID, setID: UUID) {
        guard let exerciseIndex = snapshot.exercises.firstIndex(where: { $0.id == exerciseID }),
              let setIndex = snapshot.exercises[exerciseIndex].sets.firstIndex(where: { $0.id == setID }) else {
            return
        }

        let newValue = !snapshot.exercises[exerciseIndex].sets[setIndex].isCompleted
        snapshot.exercises[exerciseIndex].sets[setIndex].isCompleted = newValue
        persistCachedSnapshot()

        let exerciseNowCompleted = snapshot.exercises[exerciseIndex].isCompleted
        playHaptic(exerciseCompleted: exerciseNowCompleted && newValue)

        if !isStandaloneSession {
            sessionClient.sendCommand(
                .setCompletion(
                    exerciseID: exerciseID,
                    setID: setID,
                    isCompleted: newValue
                )
            )
        }
    }

    func setExerciseCompletion(exerciseID: UUID, isCompleted: Bool) {
        guard let exerciseIndex = snapshot.exercises.firstIndex(where: { $0.id == exerciseID }) else {
            return
        }
        for setIndex in snapshot.exercises[exerciseIndex].sets.indices {
            snapshot.exercises[exerciseIndex].sets[setIndex].isCompleted = isCompleted
        }
        persistCachedSnapshot()
        playHaptic(exerciseCompleted: isCompleted)

        if !isStandaloneSession {
            sessionClient.sendCommand(
                .exerciseCompletion(
                    exerciseID: exerciseID,
                    isCompleted: isCompleted
                )
            )
        }
    }

    /// Запускає швидке автономне тренування прямо на Apple Watch, якщо iPhone поруч немає.
    func startStandaloneQuickWorkout() {
        let now = Date()
        let exercises = [
            WatchWorkoutExerciseItem(
                id: UUID(),
                name: "Присідання",
                equipmentShortName: "База",
                measurementUnitLabel: "повт.",
                usesWeight: false,
                sets: (1...4).map { idx in
                    WatchWorkoutSetItem(id: UUID(), index: idx, weightDisplay: "", targetValue: 10, isCompleted: false)
                }
            ),
            WatchWorkoutExerciseItem(
                id: UUID(),
                name: "Віджимання",
                equipmentShortName: "Власна вага",
                measurementUnitLabel: "повт.",
                usesWeight: false,
                sets: (1...4).map { idx in
                    WatchWorkoutSetItem(id: UUID(), index: idx, weightDisplay: "", targetValue: 12, isCompleted: false)
                }
            ),
            WatchWorkoutExerciseItem(
                id: UUID(),
                name: "Підтягування",
                equipmentShortName: "Власна вага",
                measurementUnitLabel: "повт.",
                usesWeight: false,
                sets: (1...3).map { idx in
                    WatchWorkoutSetItem(id: UUID(), index: idx, weightDisplay: "", targetValue: 8, isCompleted: false)
                }
            ),
            WatchWorkoutExerciseItem(
                id: UUID(),
                name: "Планка",
                equipmentShortName: "Кор",
                measurementUnitLabel: "сек",
                usesWeight: false,
                sets: (1...3).map { idx in
                    WatchWorkoutSetItem(id: UUID(), index: idx, weightDisplay: "", targetValue: 45, isCompleted: false)
                }
            )
        ]

        isStandaloneSession = true
        snapshot = WatchActiveWorkoutSnapshot(
            revision: snapshot.revision + 1,
            updatedAt: now,
            workoutTitle: "Автономне тренування",
            isTimerActive: true,
            timerStartedAt: now,
            activityTypeTitle: "Функціональне силове",
            totalVolumeKg: 0,
            exercises: exercises
        )
        persistCachedSnapshot()
        playHaptic(exerciseCompleted: false)
    }

    func finishStandaloneWorkout() {
        isStandaloneSession = false
        snapshot = .empty(revision: snapshot.revision + 1)
        persistCachedSnapshot()
    }

    private func applyIncomingSnapshotData(_ data: Data) {
        guard let incoming = try? JSONDecoder().decode(WatchActiveWorkoutSnapshot.self, from: data) else {
            return
        }
        // Якщо тренування активне на iPhone — синхронізуємося з iPhone і вимикаємо автономний режим.
        if incoming.hasActiveContent || !isStandaloneSession {
            isStandaloneSession = false
            snapshot = incoming
            persistCachedSnapshot()
        }
    }

    private func persistCachedSnapshot() {
        if let encoded = try? JSONEncoder().encode(snapshot) {
            userDefaults.set(encoded, forKey: Self.cachedSnapshotDefaultsKey)
        }
    }

    private func playHaptic(exerciseCompleted: Bool) {
        #if canImport(WatchKit)
        WKInterfaceDevice.current().play(exerciseCompleted ? .success : .click)
        #endif
    }
}
