import Foundation

enum SprintStartType: String, CaseIterable, Identifiable, Codable {
    case standing = "З місця стоячи"
    case blocks = "З низького старту"
    case flying = "З ходу"

    var id: String { rawValue }
}
