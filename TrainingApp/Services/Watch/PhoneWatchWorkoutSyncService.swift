import Foundation
import Observation

/// Синхронізує активне тренування та позначки виконаних підходів між iPhone (`AddWorkoutView`) і Apple Watch через локальний `WatchConnectivity`.
@MainActor
@Observable
final class PhoneWatchWorkoutSyncService {
    private let transport: any WatchConnectivityTransportProtocol
    private var processedCommandIDs: Set<UUID> = []

    private(set) var currentRevision: Int = 0
    private(set) var lastPublishedSnapshot: WatchActiveWorkoutSnapshot?

    var onApplyWatchCommand: ((WatchWorkoutCommand) -> Void)?
    var onSnapshotRequested: (() -> Void)?

    init(transport: (any WatchConnectivityTransportProtocol)? = nil) {
        let resolvedTransport = transport ?? AppleWatchConnectivityTransport()
        self.transport = resolvedTransport
        resolvedTransport.onCommandDataReceived = { [weak self] data in
            self?.handleIncomingCommandData(data)
        }
    }

    var isWatchSupported: Bool {
        transport.isSupported
    }

    var isWatchReachable: Bool {
        transport.isReachable
    }

    func activate() {
        transport.onCommandDataReceived = { [weak self] data in
            self?.handleIncomingCommandData(data)
        }
        transport.activate()
    }

    @discardableResult
    func publishActiveWorkout(
        workoutTitle: String,
        isTimerActive: Bool,
        timerStartedAt: Date?,
        activityType: WorkoutHealthActivityType,
        draftExercises: [WorkoutDraftExercise],
        now: Date = Date()
    ) -> WatchActiveWorkoutSnapshot {
        currentRevision += 1
        let snapshot = WatchActiveWorkoutSnapshot.from(
            revision: currentRevision,
            workoutTitle: workoutTitle,
            isTimerActive: isTimerActive,
            timerStartedAt: timerStartedAt,
            activityType: activityType,
            draftExercises: draftExercises,
            now: now
        )
        lastPublishedSnapshot = snapshot

        if let encoded = try? JSONEncoder().encode(snapshot) {
            transport.publishSnapshotData(encoded)
        }
        return snapshot
    }

    /// Застосовує команду завершення підходу або всієї вправи з Apple Watch до масиву чернеток тренування на iPhone.
    @discardableResult
    static func applyCommand(
        _ command: WatchWorkoutCommand,
        to draftExercises: inout [WorkoutDraftExercise]
    ) -> Bool {
        switch command.kind {
        case .setSetCompletion:
            guard let exerciseID = command.exerciseID,
                  let setID = command.setID,
                  let targetCompleted = command.isCompleted,
                  let exerciseIndex = draftExercises.firstIndex(where: { $0.id == exerciseID }),
                  let setIndex = draftExercises[exerciseIndex].setDrafts.firstIndex(where: { $0.id == setID }) else {
                return false
            }
            guard draftExercises[exerciseIndex].setDrafts[setIndex].isCompleted != targetCompleted else {
                return false
            }
            draftExercises[exerciseIndex].setDrafts[setIndex].isCompleted = targetCompleted
            return true

        case .setExerciseCompletion:
            guard let exerciseID = command.exerciseID,
                  let targetCompleted = command.isCompleted,
                  let exerciseIndex = draftExercises.firstIndex(where: { $0.id == exerciseID }) else {
                return false
            }
            let alreadyMatches = draftExercises[exerciseIndex].setDrafts.allSatisfy {
                $0.isCompleted == targetCompleted
            }
            guard !alreadyMatches && !draftExercises[exerciseIndex].setDrafts.isEmpty else {
                return false
            }
            draftExercises[exerciseIndex].setAllSetsCompleted(targetCompleted)
            return true

        case .requestSnapshot:
            return false
        }
    }

    func handleIncomingCommandData(_ data: Data) {
        guard let command = try? JSONDecoder().decode(WatchWorkoutCommand.self, from: data) else {
            return
        }
        handleIncomingCommand(command)
    }

    func handleIncomingCommand(_ command: WatchWorkoutCommand) {
        guard processedCommandIDs.insert(command.commandID).inserted else {
            return
        }
        if processedCommandIDs.count > 256 {
            processedCommandIDs.removeAll(keepingCapacity: true)
            processedCommandIDs.insert(command.commandID)
        }

        switch command.kind {
        case .requestSnapshot:
            onSnapshotRequested?()
        case .setSetCompletion, .setExerciseCompletion:
            onApplyWatchCommand?(command)
        }
    }
}
