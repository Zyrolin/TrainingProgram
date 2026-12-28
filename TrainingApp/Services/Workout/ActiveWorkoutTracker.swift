import Foundation
import Observation

/// Керує станом і таймером активного тренування у реальному часі.
@MainActor
@Observable
final class ActiveWorkoutTracker {
    private(set) var isActive: Bool = false
    private(set) var startedAt: Date?
    var selectedActivityType: WorkoutHealthActivityType = .defaultType
    var isHealthSessionRunning: Bool = false

    func start(
        activityType: WorkoutHealthActivityType? = nil,
        at startDate: Date = Date()
    ) {
        if let activityType {
            selectedActivityType = activityType
        }
        startedAt = startDate
        isActive = true
    }

    func elapsedSeconds(at now: Date = Date()) -> TimeInterval {
        guard isActive, let startedAt else { return 0 }
        return max(0, now.timeIntervalSince(startedAt))
    }

    /// Зупиняє активне тренування та повертає час старту й фактичну тривалість.
    @discardableResult
    func stop(at endDate: Date = Date()) -> (startedAt: Date, durationSeconds: TimeInterval)? {
        guard isActive, let startedAt else { return nil }
        let duration = max(1, endDate.timeIntervalSince(startedAt))
        self.isActive = false
        self.startedAt = nil
        self.isHealthSessionRunning = false
        return (startedAt: startedAt, durationSeconds: duration)
    }

    func cancel() {
        isActive = false
        startedAt = nil
        isHealthSessionRunning = false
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
