import Foundation

enum ReadinessChartMode: String, CaseIterable, Identifiable {
    case readiness = "Готовність"
    case sleep = "Сон (год)"

    var id: String { rawValue }
}
