import Foundation

struct BackupWorkoutDTO: Codable, Equatable {
    let id: UUID
    let date: Date
    let name: String
    let totalWeight: Double
    let exercises: [BackupExerciseDTO]
}
