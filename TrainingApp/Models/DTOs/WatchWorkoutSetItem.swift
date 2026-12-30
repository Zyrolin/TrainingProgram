import Foundation

struct WatchWorkoutSetItem: Identifiable, Codable, Equatable {
    let id: UUID
    let index: Int
    let weightDisplay: String
    let targetValue: Int
    var isCompleted: Bool

    func formattedPrescription(usesWeight: Bool, unitLabel: String) -> String {
        let trimmedWeight = weightDisplay.trimmingCharacters(in: .whitespacesAndNewlines)
        if usesWeight && !trimmedWeight.isEmpty && trimmedWeight != "0" {
            return "\(trimmedWeight) кг × \(targetValue) \(unitLabel)"
        }
        return "\(targetValue) \(unitLabel)"
    }
}
