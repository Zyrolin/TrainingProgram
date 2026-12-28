import Foundation

enum AssistantQuickPrompt: String, CaseIterable, Identifiable {
    case readinessOverview
    case foundationalExercises
    case complementSession
    case legsPlan
    case upperBodyPlan
    case speedExplosivePlan
    case fullBodyPlan

    var id: String { rawValue }

    var chipTitle: String {
        switch self {
        case .readinessOverview:
            return "Мій стан"
        case .foundationalExercises:
            return "Базові вправи"
        case .complementSession:
            return "Доповнити сесію"
        case .legsPlan:
            return "План: ноги"
        case .upperBodyPlan:
            return "План: верх тіла"
        case .speedExplosivePlan:
            return "План: вибух і спринт"
        case .fullBodyPlan:
            return "План: усе тіло"
        }
    }

    var iconName: String {
        switch self {
        case .readinessOverview:
            return "waveform.path.ecg"
        case .foundationalExercises:
            return "dumbbell.fill"
        case .complementSession:
            return "plus.circle.fill"
        case .legsPlan:
            return "figure.strengthtraining.traditional"
        case .upperBodyPlan:
            return "figure.rower"
        case .speedExplosivePlan:
            return "bolt.fill"
        case .fullBodyPlan:
            return "sparkles"
        }
    }

    var promptText: String {
        switch self {
        case .readinessOverview:
            return "Проаналізуй мій поточний стан за тренуваннями, стрибками та спринтами."
        case .foundationalExercises:
            return "Порекомендуй базові вправи з урахуванням моєї історії."
        case .complementSession:
            return "Які вправи варто додати, щоб збалансувати поточне тренування?"
        case .legsPlan:
            return "Склади план силового тренування на ноги та задній ланцюг."
        case .upperBodyPlan:
            return "Склади план тренування на верх тіла (груди, спина, плечі)."
        case .speedExplosivePlan:
            return "Склади план тренування на вибухову силу та швидкість для спринту і стрибків."
        case .fullBodyPlan:
            return "Склади базовий план тренування на все тіло."
        }
    }
}
