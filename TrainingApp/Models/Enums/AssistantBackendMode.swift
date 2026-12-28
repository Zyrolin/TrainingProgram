import Foundation

enum AssistantBackendMode: String, Codable, Equatable {
    case appleIntelligence
    case deterministicCatalog

    var badgeTitle: String {
        switch self {
        case .appleIntelligence:
            return "Офлайн • Apple Intelligence"
        case .deterministicCatalog:
            return "Офлайн • Локальний тренер"
        }
    }

    var detailDescription: String {
        switch self {
        case .appleIntelligence:
            return "Працює на пристрої через локальну модель Apple FoundationModels без мережі."
        case .deterministicCatalog:
            return "Працює 100% на пристрої на основі вашої історії та вбудованої бази вправ."
        }
    }

    var iconName: String {
        switch self {
        case .appleIntelligence:
            return "apple.intelligence"
        case .deterministicCatalog:
            return "cpu.fill"
        }
    }
}
