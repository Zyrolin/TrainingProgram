import Foundation

struct CatalogExerciseItem: Identifiable, Equatable, Hashable {
    let id: String
    let name: String
    let category: ExerciseCategory
    let isCustom: Bool
    let customExerciseID: UUID?
    let aliases: [String]

    init(
        id: String,
        name: String,
        category: ExerciseCategory,
        isCustom: Bool = false,
        customExerciseID: UUID? = nil,
        aliases: [String] = []
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.isCustom = isCustom
        self.customExerciseID = customExerciseID
        self.aliases = aliases
    }

    init(customExercise: CustomExercise) {
        self.id = "custom.\(customExercise.id.uuidString)"
        self.name = customExercise.name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.category = customExercise.category
        self.isCustom = true
        self.customExerciseID = customExercise.id
        self.aliases = []
    }
}
