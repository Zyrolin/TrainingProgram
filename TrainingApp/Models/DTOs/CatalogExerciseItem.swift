import Foundation

struct CatalogExerciseItem: Identifiable, Equatable, Hashable, Codable {
    let id: String
    let name: String
    let category: ExerciseCategory
    let equipment: EquipmentType
    let measurementType: ExerciseMeasurementType
    let isCustom: Bool
    let customExerciseID: UUID?
    let aliases: [String]

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case category
        case equipment
        case measurementType
        case aliases
    }

    init(
        id: String,
        name: String,
        category: ExerciseCategory,
        equipment: EquipmentType = .barbell,
        measurementType: ExerciseMeasurementType? = nil,
        isCustom: Bool = false,
        customExerciseID: UUID? = nil,
        aliases: [String] = []
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.equipment = equipment
        self.measurementType = equipment.normalizedMeasurementType(measurementType)
        self.isCustom = isCustom
        self.customExerciseID = customExerciseID
        self.aliases = aliases
    }

    init(customExercise: CustomExercise) {
        self.id = "custom.\(customExercise.id.uuidString)"
        self.name = customExercise.name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.category = customExercise.category
        self.equipment = customExercise.equipment
        self.measurementType = customExercise.measurementType
        self.isCustom = true
        self.customExerciseID = customExercise.id
        self.aliases = []
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(String.self, forKey: .id)
        self.name = try container.decode(String.self, forKey: .name)
        self.category = try container.decode(ExerciseCategory.self, forKey: .category)
        let decodedEquipment = try container.decodeIfPresent(EquipmentType.self, forKey: .equipment) ?? .barbell
        let decodedMeasurement = try container.decodeIfPresent(ExerciseMeasurementType.self, forKey: .measurementType)
        self.equipment = decodedEquipment
        self.measurementType = decodedEquipment.normalizedMeasurementType(decodedMeasurement)
        self.aliases = try container.decodeIfPresent([String].self, forKey: .aliases) ?? []
        self.isCustom = false
        self.customExerciseID = nil
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(category, forKey: .category)
        try container.encode(equipment, forKey: .equipment)
        try container.encode(measurementType, forKey: .measurementType)
        try container.encode(aliases, forKey: .aliases)
    }
}
