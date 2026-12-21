import Foundation

enum JumpChartMetric: String, CaseIterable, Identifiable {
    case height = "Висота (см)"
    case peakPower = "Потужність (Вт)"
    case rsi = "RSI"

    var id: String { rawValue }

    /// Базова вкладка за замовчуванням для всіх видів стрибків.
    static func primaryMetric(for jump: any JumpProtocol) -> JumpChartMetric {
        .height
    }

    /// Усі види стрибків мають вкладки `Висота (см)` та `Потужність (Вт)`.
    /// Для стрибків, які реалізують `RSIMeasurableJump` (напр. `DJ`), додається додаткова вкладка `RSI`.
    static func availableMetrics(for jump: any JumpProtocol) -> [JumpChartMetric] {
        var metrics: [JumpChartMetric] = [.height, .peakPower]
        if jump is any RSIMeasurableJump {
            metrics.append(.rsi)
        }
        return metrics
    }

    static func availableMetrics(for jumpType: JumpType) -> [JumpChartMetric] {
        availableMetrics(for: JumpRegistry.jump(for: jumpType))
    }

    /// Повертає поточну вкладку, якщо вона підтримується обраним видом стрибка, інакше перемикає на `Висота (см)`.
    static func normalizedMetric(_ metric: JumpChartMetric, for jump: any JumpProtocol) -> JumpChartMetric {
        let allowed = availableMetrics(for: jump)
        return allowed.contains(metric) ? metric : primaryMetric(for: jump)
    }

    static func normalizedMetric(_ metric: JumpChartMetric, for jumpType: JumpType) -> JumpChartMetric {
        normalizedMetric(metric, for: JumpRegistry.jump(for: jumpType))
    }
}
