import Foundation
import SwiftUI

enum AthleteReadinessLevel: String, CaseIterable, Codable, Equatable {
    case high
    case moderate
    case reduced
    case low

    static func from(score: Int) -> AthleteReadinessLevel {
        switch score {
        case 80...:
            return .high
        case 60..<80:
            return .moderate
        case 40..<60:
            return .reduced
        default:
            return .low
        }
    }

    var title: String {
        switch self {
        case .high:
            return "Висока готовність"
        case .moderate:
            return "Робочий стан"
        case .reduced:
            return "Неповне відновлення"
        case .low:
            return "Потрібне відновлення"
        }
    }

    var recommendation: String {
        switch self {
        case .high:
            return "Сон і відновлення в оптимальній зоні — чудовий день для інтенсивної роботи, спринтів або рекордів."
        case .moderate:
            return "Стан стабільний — виконуйте заплановане тренування у стандартному робочому обсязі."
        case .reduced:
            return "Помітна накопичена втома або дефіцит сну — варто знизити робочий обсяг на 15–20%."
        case .low:
            return "Низький ресурс відновлення — рекомендовано день відпочинку, легку розминку та повноцінний сон."
        }
    }

    var color: Color {
        switch self {
        case .high:
            return .green
        case .moderate:
            return .blue
        case .reduced:
            return .orange
        case .low:
            return .red
        }
    }

    var iconName: String {
        switch self {
        case .high:
            return "bolt.heart.fill"
        case .moderate:
            return "heart.circle.fill"
        case .reduced:
            return "bed.double.circle.fill"
        case .low:
            return "battery.25percent"
        }
    }
}
