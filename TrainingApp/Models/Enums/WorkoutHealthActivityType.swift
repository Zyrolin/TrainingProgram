import Foundation
import HealthKit

/// Тип тренувальної активності для запуску та збереження сесії в Apple Здоров'ї (`HealthKit`).
enum WorkoutHealthActivityType: String, CaseIterable, Identifiable, Codable {
    case functionalStrengthTraining
    case traditionalStrengthTraining
    case crossTraining
    case highIntensityIntervalTraining
    case trackAndField
    case coreTraining

    nonisolated static let defaultType: WorkoutHealthActivityType = .functionalStrengthTraining

    var id: String { rawValue }

    var title: String {
        switch self {
        case .functionalStrengthTraining:
            return "Функціональне силове"
        case .traditionalStrengthTraining:
            return "Класичне силове"
        case .crossTraining:
            return "Крос-тренінг"
        case .highIntensityIntervalTraining:
            return "Інтервальне (HIIT)"
        case .trackAndField:
            return "Легка атлетика"
        case .coreTraining:
            return "Кор та стабілізація"
        }
    }

    var iconName: String {
        switch self {
        case .functionalStrengthTraining:
            return "figure.strengthtraining.functional"
        case .traditionalStrengthTraining:
            return "dumbbell.fill"
        case .crossTraining:
            return "figure.cross.training"
        case .highIntensityIntervalTraining:
            return "flame.fill"
        case .trackAndField:
            return "figure.track.and.field"
        case .coreTraining:
            return "figure.core.training"
        }
    }

    var hkActivityType: HKWorkoutActivityType {
        switch self {
        case .functionalStrengthTraining:
            return .functionalStrengthTraining
        case .traditionalStrengthTraining:
            return .traditionalStrengthTraining
        case .crossTraining:
            return .crossTraining
        case .highIntensityIntervalTraining:
            return .highIntensityIntervalTraining
        case .trackAndField:
            return .trackAndField
        case .coreTraining:
            return .coreTraining
        }
    }

    var locationType: HKWorkoutSessionLocationType {
        switch self {
        case .trackAndField:
            return .outdoor
        case .functionalStrengthTraining,
             .traditionalStrengthTraining,
             .crossTraining,
             .highIntensityIntervalTraining,
             .coreTraining:
            return .indoor
        }
    }
}
