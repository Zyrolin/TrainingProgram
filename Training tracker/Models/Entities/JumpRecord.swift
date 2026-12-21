import Foundation
import SwiftData

@Model
class JumpRecord {
    var id: UUID
    var date: Date
    var height: Double
    var type: JumpType

    // Нові поля мають значення Optional або значення за замовчуванням для безпечної міграції схеми SwiftData
    var flightTime: Double?
    var contactTime: Double?
    var notes: String?
    var typeIdentifier: String? = nil

    init(
        date: Date = Date(),
        id: UUID = UUID(),
        height: Double,
        type: JumpType,
        flightTime: Double? = nil,
        contactTime: Double? = nil,
        notes: String? = nil,
        typeIdentifier: String? = nil
    ) {
        self.date = date
        self.id = id
        self.height = height
        self.type = type
        self.flightTime = flightTime
        self.contactTime = contactTime
        self.notes = notes
        self.typeIdentifier = typeIdentifier ?? type.rawValue
    }

    convenience init(
        date: Date = Date(),
        id: UUID = UUID(),
        height: Double,
        jump: any JumpProtocol,
        flightTime: Double? = nil,
        contactTime: Double? = nil,
        notes: String? = nil
    ) {
        let normalizedContact = (jump is any GroundContactJump) ? contactTime : nil
        self.init(
            date: date,
            id: id,
            height: height,
            type: jump.legacyJumpType,
            flightTime: flightTime,
            contactTime: normalizedContact,
            notes: notes,
            typeIdentifier: jump.id
        )
    }

    /// Ідентифікатор виду стрибка з fallback на збережений `type.rawValue` для старих записів у БД.
    var resolvedJumpID: String {
        if let typeIdentifier, !typeIdentifier.isEmpty {
            return typeIdentifier
        }
        return type.rawValue
    }

    /// Поліморфне представлення виду стрибка через базовий інтерфейс `JumpProtocol`.
    var jumpDefinition: any JumpProtocol {
        JumpRegistry.jump(for: self)
    }

    func jumpDefinition(in jumps: [any JumpProtocol]) -> any JumpProtocol {
        JumpRegistry.jump(for: self, in: jumps)
    }

    /// Оновлює вид стрибка через `JumpProtocol` і очищує `contactTime`, якщо новий вид не має фази контакту із землею.
    func applyJumpDefinition(_ jump: any JumpProtocol) {
        self.type = jump.legacyJumpType
        self.typeIdentifier = jump.id
        if !(jump is any GroundContactJump) {
            self.contactTime = nil
        }
    }

    /// Індекс реактивної сили (Reactive Strength Index) — доступний лише для стрибків, що реалізують `RSIMeasurableJump`.
    var rsi: Double? {
        guard let rsiJump = jumpDefinition as? any RSIMeasurableJump else {
            return nil
        }
        return rsiJump.rsi(for: self)
    }

    /// Основний відформатований результат запису відповідно до інтерфейсу стрибка (RSI або висота в см).
    var formattedPrimaryResult: String {
        jumpDefinition.formattedPrimaryMetric(for: self)
    }

    /// Розрахунок висоти стрибка (см) за часом польоту (с)
    static func heightFromFlightTime(_ flightTime: Double) -> Double {
        guard flightTime > 0 else { return 0 }
        return (9.81 * flightTime * flightTime) / 8.0 * 100.0
    }

    /// Оцінка пікової потужності (Вт) за формулою Sayers через поліморфний `JumpProtocol`
    func peakPowerWatts(bodyWeightKg: Double) -> Double? {
        jumpDefinition.peakPowerWatts(heightCm: height, bodyWeightKg: bodyWeightKg)
    }

    static func peakPowerWatts(heightCm: Double, jump: any JumpProtocol, bodyWeightKg: Double) -> Double? {
        jump.peakPowerWatts(heightCm: heightCm, bodyWeightKg: bodyWeightKg)
    }

    static func peakPowerWatts(heightCm: Double, type: JumpType, bodyWeightKg: Double) -> Double? {
        JumpRegistry.jump(for: type).peakPowerWatts(heightCm: heightCm, bodyWeightKg: bodyWeightKg)
    }
}
