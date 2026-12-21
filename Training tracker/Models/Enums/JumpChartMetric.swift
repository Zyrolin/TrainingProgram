import Foundation

enum JumpChartMetric: String, CaseIterable, Identifiable {
    case height = "Висота (см)"
    case rsi = "RSI"
    case peakPower = "Потужність (Вт)"

    var id: String { rawValue }

    /// Основна метрика графіка залежно від того, чи реалізує стрибок інтерфейс `RSIMeasurableJump`.
    static func primaryMetric(for jump: any JumpProtocol) -> JumpChartMetric {
        (jump is any RSIMeasurableJump) ? .rsi : .height
    }

    /// Для стрибків із контактом на землі (`RSIMeasurableJump`) замість висоти виводиться `RSI`,
    /// а для звичайних стрибків без попереднього приземлення — тільки `Висота (см)` (плюс потужність Sayers).
    static func availableMetrics(for jump: any JumpProtocol) -> [JumpChartMetric] {
        if jump is any RSIMeasurableJump {
            return [.rsi, .peakPower]
        }
        return [.height, .peakPower]
    }

    static func availableMetrics(for jumpType: JumpType) -> [JumpChartMetric] {
        availableMetrics(for: JumpRegistry.jump(for: jumpType))
    }

    /// Перемикає метрику на основну для обраного виду стрибка (`RSI` або `Висота (см)`), якщо поточна недоступна.
    static func normalizedMetric(_ metric: JumpChartMetric, for jump: any JumpProtocol) -> JumpChartMetric {
        let allowed = availableMetrics(for: jump)
        return allowed.contains(metric) ? metric : primaryMetric(for: jump)
    }

    static func normalizedMetric(_ metric: JumpChartMetric, for jumpType: JumpType) -> JumpChartMetric {
        normalizedMetric(metric, for: JumpRegistry.jump(for: jumpType))
    }
}
