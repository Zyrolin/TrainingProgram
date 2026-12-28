import Foundation
import SwiftData

@Model
final class CustomExercise {
    var id: UUID = UUID()
    var name: String = ""
    var category: ExerciseCategory = ExerciseCategory.legs
    var equipmentRawValue: String? = nil
    var measurementTypeRawValue: String? = nil
    var createdAt: Date = Date()
    var notes: String? = nil

    init(
        id: UUID = UUID(),
        name: String,
        category: ExerciseCategory = .legs,
        equipment: EquipmentType = .barbell,
        measurementType: ExerciseMeasurementType? = nil,
        createdAt: Date = Date(),
        notes: String? = nil
    ) {
        let resolvedMeasurement = equipment.normalizedMeasurementType(measurementType)
        self.id = id
        self.name = name
        self.category = category
        self.equipmentRawValue = equipment.rawValue
        self.measurementTypeRawValue = resolvedMeasurement.rawValue
        self.createdAt = createdAt
        self.notes = notes
    }

    var equipment: EquipmentType {
        get {
            equipmentRawValue.flatMap(EquipmentType.init(rawValue:)) ?? .barbell
        }
        set {
            equipmentRawValue = newValue.rawValue
            let normalized = newValue.normalizedMeasurementType(
                measurementTypeRawValue.flatMap(ExerciseMeasurementType.init(rawValue:))
            )
            measurementTypeRawValue = normalized.rawValue
        }
    }

    var measurementType: ExerciseMeasurementType {
        get {
            let decoded = measurementTypeRawValue.flatMap(ExerciseMeasurementType.init(rawValue:))
            return equipment.normalizedMeasurementType(decoded)
        }
        set {
            measurementTypeRawValue = equipment.normalizedMeasurementType(newValue).rawValue
        }
    }
}
