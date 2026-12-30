import Foundation
import Testing
@testable import Training_tracker

@MainActor
struct WatchWorkoutSyncTests {

    @Test func activeWorkoutSnapshotSerializesWeightedAndTimedExercisesWithCompletionCounts() throws {
        var squat = WorkoutDraftExercise(
            name: "Присідання зі штангою на спині",
            weightInput: "120",
            sets: 3,
            reps: 5
        )
        squat.toggleSetCompletion(at: 0)
        squat.toggleSetCompletion(at: 1)

        var plank = WorkoutDraftExercise(
            name: "Планка",
            equipment: .bodyweight,
            measurementType: .durationSeconds,
            setDrafts: WorkoutDraftExercise.makeUniformSetDrafts(
                weightInput: "",
                sets: 2,
                reps: 45,
                measurementType: .durationSeconds
            )
        )
        plank.setAllSetsCompleted(true)

        let startedAt = Date(timeIntervalSince1970: 1_760_100_000)
        let snapshot = WatchActiveWorkoutSnapshot.from(
            revision: 4,
            workoutTitle: "  Сила ніг  ",
            isTimerActive: true,
            timerStartedAt: startedAt,
            activityType: .functionalStrengthTraining,
            draftExercises: [squat, plank],
            now: startedAt.addingTimeInterval(300)
        )

        #expect(snapshot.hasActiveContent)
        #expect(snapshot.workoutTitle == "Сила ніг")
        #expect(snapshot.isTimerActive)
        #expect(snapshot.timerStartedAt == startedAt)
        #expect(snapshot.totalSetsCount == 5)
        #expect(snapshot.completedSetsCount == 4)
        #expect(snapshot.completedExercisesCount == 1)
        #expect(abs(snapshot.totalVolumeKg - 1800.0) < 0.001)

        let data = try JSONEncoder().encode(snapshot)
        let decoded = try JSONDecoder().decode(WatchActiveWorkoutSnapshot.self, from: data)
        #expect(decoded == snapshot)

        let decodedSquatSet = try #require(decoded.exercises.first?.sets.first)
        #expect(
            decodedSquatSet.formattedPrescription(usesWeight: true, unitLabel: "повт.")
                == "120 кг × 5 повт."
        )

        let decodedPlankSet = try #require(decoded.exercises.last?.sets.first)
        #expect(
            decodedPlankSet.formattedPrescription(usesWeight: false, unitLabel: "сек")
                == "45 сек"
        )
    }

    @Test func phoneWatchSyncServicePublishesSnapshotsAppliesSetAndExerciseCompletionsAndDeduplicatesCommands() throws {
        let mockTransport = MockWatchConnectivityTransport()
        let service = PhoneWatchWorkoutSyncService(transport: mockTransport)
        service.activate()
        #expect(mockTransport.didActivate)

        let bench = WorkoutDraftExercise(
            name: "Жим штанги лежачи",
            weightInput: "95",
            sets: 3,
            reps: 6
        )
        let pullUps = WorkoutDraftExercise(
            name: "Підтягування прямим хватом",
            equipment: .bodyweight,
            measurementType: .repsOnly,
            setDrafts: WorkoutDraftExercise.makeUniformSetDrafts(
                weightInput: "",
                sets: 3,
                reps: 10,
                measurementType: .repsOnly
            )
        )
        var drafts = [bench, pullUps]

        var snapshotRequestCount = 0
        service.onSnapshotRequested = {
            snapshotRequestCount += 1
        }
        service.onApplyWatchCommand = { command in
            _ = PhoneWatchWorkoutSyncService.applyCommand(command, to: &drafts)
        }

        let published1 = service.publishActiveWorkout(
            workoutTitle: "Верх тіла",
            isTimerActive: true,
            timerStartedAt: Date(),
            activityType: .traditionalStrengthTraining,
            draftExercises: drafts
        )
        #expect(published1.revision == 1)
        #expect(mockTransport.publishedPayloads.count == 1)

        // 1) Apple Watch запитує свіжий знімок при запуску
        let requestCmd = WatchWorkoutCommand.requestSnapshot()
        try mockTransport.simulateIncomingCommand(requestCmd)
        #expect(snapshotRequestCount == 1)

        // 2) Apple Watch позначає 1-й підхід жиму виконаним (плюс повторна доставка з тим самим commandID)
        let firstSetID = try #require(drafts[0].setDrafts.first?.id)
        let duplicateCommandID = UUID()
        let setDoneCmd = WatchWorkoutCommand.setCompletion(
            exerciseID: bench.id,
            setID: firstSetID,
            isCompleted: true,
            commandID: duplicateCommandID
        )
        try mockTransport.simulateIncomingCommand(setDoneCmd)
        try mockTransport.simulateIncomingCommand(setDoneCmd) // дублікат (sendMessage + transferUserInfo)

        #expect(drafts[0].setDrafts[0].isCompleted == true)
        #expect(drafts[0].setDrafts[1].isCompleted == false)
        #expect(drafts[0].completedSetsCount == 1)
        #expect(!drafts[0].isExerciseCompleted)

        // 3) Apple Watch позначає всю вправу «Підтягування» виконаною одним натисканням
        let exerciseDoneCmd = WatchWorkoutCommand.exerciseCompletion(
            exerciseID: pullUps.id,
            isCompleted: true
        )
        try mockTransport.simulateIncomingCommand(exerciseDoneCmd)
        #expect(drafts[1].isExerciseCompleted)
        #expect(drafts[1].completedSetsCount == 3)

        // 4) Повторна публікація на годинник збільшує ревізію та передає оновлений прогрес (4/6 підходів)
        let published2 = service.publishActiveWorkout(
            workoutTitle: "Верх тіла",
            isTimerActive: true,
            timerStartedAt: Date(),
            activityType: .traditionalStrengthTraining,
            draftExercises: drafts
        )
        #expect(published2.revision == 2)
        #expect(published2.completedSetsCount == 4)
        #expect(published2.completedExercisesCount == 1)

        let lastWireData = try #require(mockTransport.publishedPayloads.last)
        let wireDecoded = try JSONDecoder().decode(WatchActiveWorkoutSnapshot.self, from: lastWireData)
        #expect(wireDecoded.completedSetsCount == 4)
    }
}

@MainActor
private final class MockWatchConnectivityTransport: WatchConnectivityTransportProtocol {
    var isSupported: Bool = true
    var isReachable: Bool = true
    var onCommandDataReceived: ((Data) -> Void)?

    var didActivate = false
    var publishedPayloads: [Data] = []

    func activate() {
        didActivate = true
    }

    func publishSnapshotData(_ data: Data) {
        publishedPayloads.append(data)
    }

    func simulateIncomingCommand(_ command: WatchWorkoutCommand) throws {
        let data = try JSONEncoder().encode(command)
        onCommandDataReceived?(data)
    }
}
