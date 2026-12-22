import Foundation

struct BackupJumpDTO: Codable, Equatable {
    let id: UUID
    let date: Date
    let height: Double
    let typeRawValue: String
    let typeIdentifier: String?
    let flightTime: Double?
    let contactTime: Double?
    let notes: String?
}
