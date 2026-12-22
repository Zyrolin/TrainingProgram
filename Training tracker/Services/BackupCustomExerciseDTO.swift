import Foundation

struct BackupCustomExerciseDTO: Codable, Equatable {
    let id: UUID
    let name: String
    let categoryRawValue: String
    let createdAt: Date
    let notes: String?
}
