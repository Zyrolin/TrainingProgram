import Foundation

struct WatchActiveWorkoutSnapshot: Codable, Equatable {
    nonisolated static let payloadKey = "watchActiveWorkoutSnapshotData"

    let revision: Int
    let updatedAt: Date
    let workoutTitle: String
    let isTimerActive: Bool
    let timerStartedAt: Date?
    let activityTypeTitle: String
    let totalVolumeKg: Double
    var exercises: [WatchWorkoutExerciseItem]

    var hasActiveContent: Bool {
        isTimerActive || !exercises.isEmpty
    }

    var totalSetsCount: Int {
        exercises.reduce(0) { $0 + $1.sets.count }
    }

    var completedSetsCount: Int {
        exercises.reduce(0) { $0 + $1.completedSetsCount }
    }

    var completedExercisesCount: Int {
        exercises.reduce(0) { $0 + ($1.isCompleted ? 1 : 0) }
    }

    static func empty(revision: Int = 0, now: Date = Date()) -> WatchActiveWorkoutSnapshot {
        WatchActiveWorkoutSnapshot(
            revision: revision,
            updatedAt: now,
            workoutTitle: "",
            isTimerActive: false,
            timerStartedAt: nil,
            activityTypeTitle: "Функціональне силове",
            totalVolumeKg: 0,
            exercises: []
        )
    }

    func elapsedSeconds(at now: Date = Date()) -> TimeInterval {
        guard isTimerActive, let timerStartedAt else { return 0 }
        return max(0, now.timeIntervalSince(timerStartedAt))
    }

    static func formatElapsedTime(_ seconds: TimeInterval) -> String {
        let totalSeconds = max(0, Int(seconds.rounded(.down)))
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let secs = totalSeconds % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%02d:%02d", minutes, secs)
    }
}
