import Foundation

struct BackupProfileDTO: Codable, Equatable {
    let id: UUID
    let name: String?
    let heightCm: Double?
    let bodyWeightKg: Double?
    let updatedAt: Date
}
