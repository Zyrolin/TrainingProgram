import Foundation

struct BackupSprintDTO: Codable, Equatable {
    let id: UUID
    let date: Date
    let distance: Double
    let time: Double
    let splits: [Double]
    let splitDistances: [Double]?
    let startTypeRawValue: String
    let surfaceRawValue: String
    let notes: String?
}
