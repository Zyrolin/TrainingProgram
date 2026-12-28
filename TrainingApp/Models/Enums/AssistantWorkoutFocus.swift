import Foundation

enum AssistantWorkoutFocus: String, CaseIterable, Identifiable, Equatable {
    case legs
    case upperBody
    case explosiveAndSpeed
    case fullBody
    case coreAndRecovery

    var id: String { rawValue }

    var planTitle: String {
        switch self {
        case .legs:
            return "Сила ніг та заднього ланцюга"
        case .upperBody:
            return "Верх тіла: жими та тяги"
        case .explosiveAndSpeed:
            return "Вибухова сила та швидкість"
        case .fullBody:
            return "Базове тренування всього тіла"
        case .coreAndRecovery:
            return "Кор, стабілізація та відновлення"
        }
    }

    var primaryCategories: [ExerciseCategory] {
        switch self {
        case .legs:
            return [.legs, .armsAndCore]
        case .upperBody:
            return [.chestAndShoulders, .back, .armsAndCore]
        case .explosiveAndSpeed:
            return [.explosiveAndTrack, .legs, .armsAndCore]
        case .fullBody:
            return [.legs, .chestAndShoulders, .back, .armsAndCore]
        case .coreAndRecovery:
            return [.armsAndCore, .back, .legs]
        }
    }
}
