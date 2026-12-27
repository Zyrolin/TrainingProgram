import Foundation

/// Підсумок останньої активності атлета для вкладки «Стан».
struct AthleteActivitySummary {
    let lastWorkoutDate: Date?
    let lastJumpDate: Date?
    let lastSprintDate: Date?
    let workoutsInWindow: Int
    let jumpsInWindow: Int
    let sprintsInWindow: Int
    let windowDays: Int

    var lastActivityDate: Date? {
        [lastWorkoutDate, lastJumpDate, lastSprintDate].compactMap { $0 }.max()
    }

    var totalEntriesInWindow: Int {
        workoutsInWindow + jumpsInWindow + sprintsInWindow
    }

    /// Кількість календарних днів від останньої активності до `now` (0 — сьогодні).
    func daysSinceLastActivity(now: Date = Date(), calendar: Calendar = .current) -> Int? {
        guard let lastActivityDate else { return nil }
        let lastDay = calendar.startOfDay(for: lastActivityDate)
        let today = calendar.startOfDay(for: now)
        let days = calendar.dateComponents([.day], from: lastDay, to: today).day ?? 0
        return max(0, days)
    }

    /// Людиночитний опис давності останньої активності українською.
    func lastActivityDescription(now: Date = Date(), calendar: Calendar = .current) -> String {
        guard let days = daysSinceLastActivity(now: now, calendar: calendar) else {
            return "Ще немає записів"
        }
        switch days {
        case 0:
            return "Сьогодні"
        case 1:
            return "Вчора"
        default:
            return "\(days) дн. тому"
        }
    }
}
