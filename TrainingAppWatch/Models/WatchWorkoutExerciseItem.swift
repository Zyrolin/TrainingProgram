import Foundation

struct WatchWorkoutExerciseItem: Identifiable, Codable, Equatable {
    let id: UUID
    let name: String
    let equipmentShortName: String
    let measurementUnitLabel: String
    let usesWeight: Bool
    var sets: [WatchWorkoutSetItem]

    var completedSetsCount: Int {
        sets.reduce(0) { $0 + ($1.isCompleted ? 1 : 0) }
    }

    var isCompleted: Bool {
        !sets.isEmpty && sets.allSatisfy(\.isCompleted)
    }
}
