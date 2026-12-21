import Foundation
import SwiftData

@Model
final class CustomExercise {
    var id: UUID = UUID()
    var name: String = ""
    var category: ExerciseCategory = ExerciseCategory.legs
    var createdAt: Date = Date()
    var notes: String? = nil

    init(
        id: UUID = UUID(),
        name: String,
        category: ExerciseCategory = .legs,
        createdAt: Date = Date(),
        notes: String? = nil
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.createdAt = createdAt
        self.notes = notes
    }
}
