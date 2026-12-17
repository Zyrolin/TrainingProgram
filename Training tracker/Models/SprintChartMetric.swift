import Foundation

enum SprintChartMetric: String, CaseIterable, Identifiable {
    case time = "Час (с)"
    case speed = "Швидкість (м/с)"

    var id: String { rawValue }
}
