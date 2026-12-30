import Foundation

enum WatchWorkoutCommandKind: String, Codable, Equatable {
    case setSetCompletion
    case setExerciseCompletion
    case requestSnapshot
}
