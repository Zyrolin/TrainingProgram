import Foundation
import SwiftData

enum SprintStartType: String, CaseIterable, Identifiable, Codable {
    case standing = "З місця стоячи"
    case blocks = "З низького старту"
    case flying = "З ходу"

    var id: String { rawValue }
}

enum SprintSurface: String, CaseIterable, Identifiable, Codable {
    case track = "Бігова доріжка"
    case indoor = "Зал"
    case turf = "Газон"
    case asphalt = "Асфальт"

    var id: String { rawValue }
}

@Model
class SprintRecord {
    var id: UUID
    var date: Date
    var distance: Double
    var time: Double
    var splits: [Double]
    var startType: SprintStartType
    var surface: SprintSurface
    var notes: String?

    init(
        id: UUID = UUID(),
        date: Date = Date(),
        distance: Double,
        time: Double,
        splits: [Double] = [],
        startType: SprintStartType = .standing,
        surface: SprintSurface = .track,
        notes: String? = nil
    ) {
        self.id = id
        self.date = date
        self.distance = distance
        self.time = time
        self.splits = splits
        self.startType = startType
        self.surface = surface
        self.notes = notes
    }

    /// Середня швидкість у м/с
    var averageSpeedMPS: Double {
        guard time > 0, distance > 0 else { return 0 }
        return distance / time
    }

    /// Середня швидкість у км/год
    var averageSpeedKMH: Double {
        averageSpeedMPS * 3.6
    }

    static let presetDistances: [Double] = [10, 20, 30, 40, 60, 100]
}
