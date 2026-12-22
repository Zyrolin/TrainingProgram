import Foundation

struct TrainingBackupPayload: Codable, Equatable {
    static let currentSchemaVersion = 1

    let schemaVersion: Int
    let exportedAt: Date
    let profile: BackupProfileDTO?
    let customExercises: [BackupCustomExerciseDTO]
    let templates: [BackupTemplateDTO]
    let workouts: [BackupWorkoutDTO]
    let jumps: [BackupJumpDTO]
    let sprints: [BackupSprintDTO]
}
