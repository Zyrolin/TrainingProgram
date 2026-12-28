import Foundation

/// Інтерфейс розрахунку та відображення індексу реактивної сили (RSI),
/// який може застосовуватися лише до стрибків із приземленням або затримкою на землі (`GroundContactJump`).
protocol RSIMeasurableJump: GroundContactJump {
    /// Обчислює RSI за висотою стрибка (см) та часом контакту з опорою (с): `RSI = (height / 100) / contactTime`.
    func calculateRSI(heightCm: Double, contactTime: Double?) -> Double?

    /// Обчислює RSI для збереженого запису `JumpRecord`.
    func rsi(for record: JumpRecord) -> Double?

    /// Форматує значення RSI для відображення в інтерфейсі.
    func formattedRSI(_ value: Double) -> String
}

extension RSIMeasurableJump {
    func calculateRSI(heightCm: Double, contactTime: Double?) -> Double? {
        guard heightCm > 0, let contactTime, isValidContactTime(contactTime) else {
            return nil
        }
        return (heightCm / 100.0) / contactTime
    }

    func rsi(for record: JumpRecord) -> Double? {
        calculateRSI(heightCm: record.height, contactTime: record.contactTime)
    }

    func formattedRSI(_ value: Double) -> String {
        String(format: "RSI %.2f", value)
    }

    func primaryMetricValue(for record: JumpRecord) -> Double? {
        rsi(for: record)
    }

    func formattedPrimaryMetric(for record: JumpRecord) -> String {
        let heightString = formattedHeight(for: record)
        guard let rsiValue = rsi(for: record) else {
            return heightString
        }
        return "\(heightString) • \(formattedRSI(rsiValue))"
    }
}
