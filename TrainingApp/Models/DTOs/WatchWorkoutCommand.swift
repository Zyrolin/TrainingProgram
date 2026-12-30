import Foundation

struct WatchWorkoutCommand: Codable, Equatable {
    nonisolated static let payloadKey = "watchWorkoutCommandData"

    let commandID: UUID
    let kind: WatchWorkoutCommandKind
    let exerciseID: UUID?
    let setID: UUID?
    let isCompleted: Bool?
    let sentAt: Date

    init(
        commandID: UUID = UUID(),
        kind: WatchWorkoutCommandKind,
        exerciseID: UUID? = nil,
        setID: UUID? = nil,
        isCompleted: Bool? = nil,
        sentAt: Date = Date()
    ) {
        self.commandID = commandID
        self.kind = kind
        self.exerciseID = exerciseID
        self.setID = setID
        self.isCompleted = isCompleted
        self.sentAt = sentAt
    }

    static func setCompletion(
        exerciseID: UUID,
        setID: UUID,
        isCompleted: Bool,
        commandID: UUID = UUID(),
        sentAt: Date = Date()
    ) -> WatchWorkoutCommand {
        WatchWorkoutCommand(
            commandID: commandID,
            kind: .setSetCompletion,
            exerciseID: exerciseID,
            setID: setID,
            isCompleted: isCompleted,
            sentAt: sentAt
        )
    }

    static func exerciseCompletion(
        exerciseID: UUID,
        isCompleted: Bool,
        commandID: UUID = UUID(),
        sentAt: Date = Date()
    ) -> WatchWorkoutCommand {
        WatchWorkoutCommand(
            commandID: commandID,
            kind: .setExerciseCompletion,
            exerciseID: exerciseID,
            setID: nil,
            isCompleted: isCompleted,
            sentAt: sentAt
        )
    }

    static func requestSnapshot(
        commandID: UUID = UUID(),
        sentAt: Date = Date()
    ) -> WatchWorkoutCommand {
        WatchWorkoutCommand(
            commandID: commandID,
            kind: .requestSnapshot,
            sentAt: sentAt
        )
    }
}
