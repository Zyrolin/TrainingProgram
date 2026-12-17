import Foundation
import SwiftUI

enum CNSReadinessLevel {
    case optimal
    case normal
    case mildFatigue
    case highFatigue

    var title: String {
        switch self {
        case .optimal:
            return "Висока готовність"
        case .normal:
            return "Норма"
        case .mildFatigue:
            return "Помірна втома ЦНС"
        case .highFatigue:
            return "Втома ЦНС"
        }
    }

    var recommendation: String {
        switch self {
        case .optimal:
            return "Можна планувати максимальну інтенсивність та спринти."
        case .normal:
            return "Стабільний стан — дотримуйтесь планового навантаження."
        case .mildFatigue:
            return "Помірне зниження CMJ. Слідкуйте за відновленням."
        case .highFatigue:
            return "Суттєвий спад CMJ. Рекомендовано розвантажувальне тренування."
        }
    }

    var color: Color {
        switch self {
        case .optimal:
            return .green
        case .normal:
            return .blue
        case .mildFatigue:
            return .orange
        case .highFatigue:
            return .red
        }
    }

    var iconName: String {
        switch self {
        case .optimal:
            return "bolt.circle.fill"
        case .normal:
            return "checkmark.circle.fill"
        case .mildFatigue:
            return "exclamationmark.triangle.fill"
        case .highFatigue:
            return "battery.25percent"
        }
    }
}
