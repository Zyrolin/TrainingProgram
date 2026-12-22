import Foundation

struct BackupTemplateDTO: Codable, Equatable {
    let name: String
    let exercises: [BackupExerciseDTO]
}
