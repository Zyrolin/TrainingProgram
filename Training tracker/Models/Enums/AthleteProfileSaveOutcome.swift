import Foundation

enum AthleteProfileSaveOutcome: Equatable {
    case saved(name: String?, heightCm: Double?, bodyWeightKg: Double?)
    case invalidHeight
    case invalidWeight
    case emptyProfile
}
