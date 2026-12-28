import Foundation

struct BackupCustomExerciseDTO: Codable, Equatable {
    let id: UUID
    let name: String
    let categoryRawValue: String
    let equipmentRawValue: String?
    let measurementTypeRawValue: String?
    let createdAt: Date
    let notes: String?

    init(
        id: UUID,
        name: String,
        categoryRawValue: String,
        equipmentRawValue: String? = nil,
        measurementTypeRawValue: String? = nil,
        createdAt: Date,
        notes: String?
    ) {
        self.id = id
        self.name = name
        self.categoryRawValue = categoryRawValue
        self.equipmentRawValue = equipmentRawValue
        self.measurementTypeRawValue = measurementTypeRawValue
        self.createdAt = createdAt
        self.notes = notes
    }
}
