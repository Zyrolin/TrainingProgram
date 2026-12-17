import Foundation

struct ExerciseProgressPoint: Identifiable, Equatable {
    let id: UUID
    let date: Date
    let workoutName: String
    let maxWeight: Double
    let totalVolume: Double
}
