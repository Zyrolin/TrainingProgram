import Foundation

enum SprintSurface: String, CaseIterable, Identifiable, Codable {
    case track = "Бігова доріжка"
    case indoor = "Зал"
    case turf = "Газон"
    case asphalt = "Асфальт"

    var id: String { rawValue }
}
