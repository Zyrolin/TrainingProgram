import Foundation

/// Базовий інтерфейс виду стрибка (протокольно-орієнтований аналог абстрактного базового класу),
/// через який код UI та аналітики працює поліморфно з будь-яким видом стрибка.
protocol JumpProtocol {
    /// Унікальний стабільний ідентифікатор виду стрибка (сумісний зі збереженими записами БД).
    var id: String { get }

    /// Повна назва виду стрибка українською мовою.
    var title: String { get }

    /// Коротка назва для карток PR та сегментованих перемикачів (напр. "SJ", "CMJ", "Box", "DJ").
    var shortName: String { get }

    /// Базовий кейс `JumpType` для зворотної сумісності зі схемою SwiftData у `JumpRecord`.
    var legacyJumpType: JumpType { get }

    /// Підтримувані режими вимірювання для цього виду стрибка.
    var supportedMeasurementModes: [JumpMeasurementMode] { get }

    /// Чи використовується цей стрибок для моніторингу готовності ЦНС та як чисельник індексу EUR.
    var isCountermovementJump: Bool { get }

    /// Чи використовується цей стрибок як базовий стрибок із підсіду (знаменник індексу EUR).
    var isSquatJump: Bool { get }

    /// Оцінка пікової потужності (Вт) за формулою Sayers для заданої висоти (см) та ваги тіла (кг).
    func peakPowerWatts(heightCm: Double, bodyWeightKg: Double) -> Double?

    /// Відформатована висота стрибка (`см`) для виводу в інтерфейсі.
    func formattedHeight(for record: JumpRecord) -> String

    /// Основне числове значення результату запису для порівняння PR.
    func primaryMetricValue(for record: JumpRecord) -> Double?

    /// Відформатований рядок основного результату запису для виводу на екран.
    func formattedPrimaryMetric(for record: JumpRecord) -> String
}

extension JumpProtocol {
    var supportedMeasurementModes: [JumpMeasurementMode] {
        JumpMeasurementMode.allCases
    }

    var isCountermovementJump: Bool {
        false
    }

    var isSquatJump: Bool {
        false
    }

    func formattedHeight(for record: JumpRecord) -> String {
        guard record.height > 0 else { return "—" }
        return String(format: "%.1f см", record.height)
    }

    func primaryMetricValue(for record: JumpRecord) -> Double? {
        guard record.height > 0 else { return nil }
        return record.height
    }

    func formattedPrimaryMetric(for record: JumpRecord) -> String {
        formattedHeight(for: record)
    }
}
