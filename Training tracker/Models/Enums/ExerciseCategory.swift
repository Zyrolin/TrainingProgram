import Foundation

enum ExerciseCategory: String, CaseIterable, Identifiable, Codable {
    case legs = "Ноги та сідниці"
    case back = "Спина та тяги"
    case chestAndShoulders = "Груди та плечі"
    case explosiveAndTrack = "Вибухова сила та СФП"
    case armsAndCore = "Руки та кор"

    var id: String { rawValue }

    var shortName: String {
        switch self {
        case .legs: "Ноги"
        case .back: "Спина"
        case .chestAndShoulders: "Груди/Плечі"
        case .explosiveAndTrack: "Вибухова/СФП"
        case .armsAndCore: "Руки/Кор"
        }
    }

    var iconName: String {
        switch self {
        case .legs: "figure.strengthtraining.traditional"
        case .back: "figure.rower"
        case .chestAndShoulders: "dumbbell.fill"
        case .explosiveAndTrack: "bolt.fill"
        case .armsAndCore: "figure.core.training"
        }
    }
}
