import Foundation

struct BackupExerciseDTO: Codable, Equatable {
    let id: UUID
    let exerciseName: String
    let weight: Double
    let sets: Int
    let reps: Int
}
