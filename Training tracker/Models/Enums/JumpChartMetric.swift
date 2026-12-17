import Foundation

enum JumpChartMetric: String, CaseIterable, Identifiable {
    case height = "Висота (см)"
    case rsi = "RSI"
    case peakPower = "Потужність (Вт)"

    var id: String { rawValue }
}
