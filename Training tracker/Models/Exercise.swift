import Foundation
import SwiftData

@Model
class Exercise{
    var id: UUID
    var exerciseName: String
    var weight: Double
    var sets: Int
    var reps: Int
    init(exerciseName: String, weight: Double, sets: Int, reps: Int) {
        self.id = UUID()
        self.exerciseName = exerciseName
        self.weight = weight
        self.sets = sets
        self.reps = reps
    }
}
