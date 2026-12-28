import Foundation

enum ProgressPeriod: String, CaseIterable, Identifiable {
    case week = "Тиждень"
    case month = "Місяць"
    case threeMonths = "3 місяці"
    case allTime = "Весь час"

    var id: String { rawValue }

    var startDate: Date? {
        let calendar = Calendar.current
        let now = Date()
        switch self {
        case .week:
            return calendar.date(byAdding: .day, value: -7, to: now)
        case .month:
            return calendar.date(byAdding: .month, value: -1, to: now)
        case .threeMonths:
            return calendar.date(byAdding: .month, value: -3, to: now)
        case .allTime:
            return nil
        }
    }
}
