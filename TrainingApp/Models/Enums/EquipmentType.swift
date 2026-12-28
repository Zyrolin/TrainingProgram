import Foundation

enum EquipmentType: String, CaseIterable, Identifiable, Codable {
    case barbell = "Штанга / гриф"
    case dumbbell = "Гантелі"
    case kettlebell = "Гиря"
    case machine = "Тренажер"
    case cable = "Блок / кросовер"
    case bodyweight = "Власна вага"
    case resistanceBand = "Еспандер"
    case medicineBall = "Медбол"
    case sled = "Сани / інвентар"

    var id: String { rawValue }

    var shortName: String {
        switch self {
        case .barbell: "Штанга"
        case .dumbbell: "Гантелі"
        case .kettlebell: "Гиря"
        case .machine: "Тренажер"
        case .cable: "Блок"
        case .bodyweight: "Власна вага"
        case .resistanceBand: "Еспандер"
        case .medicineBall: "Медбол"
        case .sled: "Сани/Інвентар"
        }
    }

    var iconName: String {
        switch self {
        case .barbell: "figure.strengthtraining.traditional"
        case .dumbbell: "dumbbell.fill"
        case .kettlebell: "scalemass.fill"
        case .machine: "gearshape.2.fill"
        case .cable: "cable.connector"
        case .bodyweight: "figure.walk"
        case .resistanceBand: "circle.dotted"
        case .medicineBall: "basketball.fill"
        case .sled: "bolt.horizontal.fill"
        }
    }

    /// Допустимі типи вимірювання для цього виду обладнання.
    var allowedMeasurementTypes: [ExerciseMeasurementType] {
        switch self {
        case .barbell, .dumbbell, .kettlebell:
            [.weightAndReps, .weightAndDuration, .weightAndDistance]
        case .machine:
            [.weightAndReps, .weightAndDuration, .durationSeconds, .distanceMeters]
        case .cable:
            [.weightAndReps, .weightAndDuration]
        case .bodyweight:
            [.repsOnly, .durationSeconds, .weightAndReps, .weightAndDuration, .distanceMeters]
        case .resistanceBand:
            [.repsOnly, .durationSeconds, .distanceMeters]
        case .medicineBall:
            [.weightAndReps, .repsOnly, .weightAndDistance, .distanceMeters]
        case .sled:
            [.weightAndDistance, .distanceMeters, .durationSeconds, .repsOnly, .weightAndReps]
        }
    }

    /// Тип вимірювання за замовчуванням для цього обладнання.
    var defaultMeasurementType: ExerciseMeasurementType {
        allowedMeasurementTypes.first ?? .weightAndReps
    }

    func isAllowed(_ measurementType: ExerciseMeasurementType) -> Bool {
        allowedMeasurementTypes.contains(measurementType)
    }

    /// Повертає переданий тип вимірювання, якщо він допустимий для цього обладнання, або дефолтний допустимий.
    func normalizedMeasurementType(_ proposed: ExerciseMeasurementType?) -> ExerciseMeasurementType {
        if let proposed, isAllowed(proposed) {
            return proposed
        }
        return defaultMeasurementType
    }
}
