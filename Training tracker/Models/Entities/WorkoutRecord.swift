import Foundation
import SwiftData

@Model
class WorkoutRecord {
    var id: UUID = UUID()
    var date: Date = Date()
    var name: String = "Тренування"
    var totalWeight: Double = 0.0

    @Relationship(deleteRule: .cascade) var exercises: [Exercise] = []

    init(
        id: UUID = UUID(),
        exercises: [Exercise] = [],
        date: Date = Date(),
        name: String = "Тренування",
        totalWeight: Double? = nil
    ) {
        self.id = id
        self.date = date
        self.exercises = exercises
        self.name = name
        self.totalWeight = totalWeight ?? Self.calculateTotalWeight(for: exercises)
    }

    static func calculateTotalWeight(for exercises: [Exercise]) -> Double {
        exercises.reduce(0.0) { partialResult, exercise in
            partialResult + exercise.weight * Double(exercise.sets * exercise.reps)
        }
    }

    func recalculateTotalWeight() {
        totalWeight = Self.calculateTotalWeight(for: exercises)
    }
}
