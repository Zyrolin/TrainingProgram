import Foundation

/// Аналітика для головної вкладки «Стан»: остання активність і найкращі результати.
struct StatusAnalytics {
    nonisolated static let defaultWindowDays = 7

    static func activitySummary(
        workouts: [WorkoutRecord],
        jumps: [JumpRecord],
        sprints: [SprintRecord],
        now: Date = Date(),
        windowDays: Int = StatusAnalytics.defaultWindowDays,
        calendar: Calendar = .current
    ) -> AthleteActivitySummary {
        let safeWindowDays = max(1, windowDays)
        let windowStart = calendar.date(byAdding: .day, value: -safeWindowDays, to: now) ?? now

        func isInWindow(_ date: Date) -> Bool {
            date >= windowStart && date <= now
        }

        return AthleteActivitySummary(
            lastWorkoutDate: workouts.map(\.date).max(),
            lastJumpDate: jumps.map(\.date).max(),
            lastSprintDate: sprints.map(\.date).max(),
            workoutsInWindow: workouts.filter { isInWindow($0.date) }.count,
            jumpsInWindow: jumps.filter { isInWindow($0.date) }.count,
            sprintsInWindow: sprints.filter { isInWindow($0.date) }.count,
            windowDays: safeWindowDays
        )
    }

    /// Найкращий (найшвидший) забіг для кожної дистанції.
    static func bestSprintsByDistance(from sprints: [SprintRecord]) -> [Double: SprintRecord] {
        var result: [Double: SprintRecord] = [:]
        for sprint in sprints where sprint.time > 0 {
            if let currentBest = result[sprint.distance], currentBest.time <= sprint.time {
                continue
            }
            result[sprint.distance] = sprint
        }
        return result
    }

    /// Дистанції для блоку рекордів спринтів: базові + усі дистанції, на яких є записи.
    static func personalRecordDistances(
        for bestSprints: [Double: SprintRecord],
        baseDistances: [Double] = [10, 30, 60, 100]
    ) -> [Double] {
        Array(Set(baseDistances).union(bestSprints.keys)).sorted()
    }
}
