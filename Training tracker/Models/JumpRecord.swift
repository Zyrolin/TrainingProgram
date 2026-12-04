import Foundation
import SwiftData

enum JumpType: String, CaseIterable, Identifiable, Codable {
    case squatJump = "Стрибок із підсіду"
    case contermovementJump = "Стрибок з контр-рухом"
    case boxJump = "Стрибок з ящика"
    case dropJump = "Стрибок у глибину (DJ)"

    var id: String { rawValue }

    var shortName: String {
        switch self {
        case .squatJump: "SJ"
        case .contermovementJump: "CMJ"
        case .boxJump: "Box"
        case .dropJump: "DJ"
        }
    }
}

@Model
class JumpRecord {
    var id: UUID
    var date: Date
    var height: Double
    var type: JumpType

    // Нові поля мають значення Optional для безпечної міграції схеми SwiftData
    var flightTime: Double?
    var contactTime: Double?
    var notes: String?

    init(
        date: Date = Date(),
        id: UUID = UUID(),
        height: Double,
        type: JumpType,
        flightTime: Double? = nil,
        contactTime: Double? = nil,
        notes: String? = nil
    ) {
        self.date = date
        self.id = id
        self.height = height
        self.type = type
        self.flightTime = flightTime
        self.contactTime = contactTime
        self.notes = notes
    }

    /// Індекс реактивної сили (Reactive Strength Index)
    var rsi: Double? {
        guard let contactTime, contactTime > 0, height > 0 else {
            return nil
        }
        return (height / 100.0) / contactTime
    }

    /// Розрахунок висоти стрибка (см) за часом польоту (с)
    static func heightFromFlightTime(_ flightTime: Double) -> Double {
        guard flightTime > 0 else { return 0 }
        return (9.81 * flightTime * flightTime) / 8.0 * 100.0
    }

    /// Оцінка пікової потужності (Вт) за формулою Sayers
    func peakPowerWatts(bodyWeightKg: Double) -> Double? {
        Self.peakPowerWatts(heightCm: height, type: type, bodyWeightKg: bodyWeightKg)
    }

    static func peakPowerWatts(heightCm: Double, type: JumpType, bodyWeightKg: Double) -> Double? {
        guard bodyWeightKg > 0, heightCm > 0 else { return nil }
        let power: Double
        switch type {
        case .squatJump:
            power = 51.9 * heightCm + 48.9 * bodyWeightKg - 2007.0
        case .contermovementJump, .dropJump, .boxJump:
            power = 60.7 * heightCm + 45.3 * bodyWeightKg - 2055.0
        }
        return max(0, power)
    }
}

