import Foundation

struct BackupExerciseDTO: Codable, Equatable {
    let id: UUID
    let exerciseName: String
    let weight: Double
    let sets: Int
    let reps: Int
    let setWeights: [Double]?
    let setReps: [Int]?

    init(
        id: UUID,
        exerciseName: String,
        weight: Double,
        sets: Int,
        reps: Int,
        setWeights: [Double]? = nil,
        setReps: [Int]? = nil
    ) {
        self.id = id
        self.exerciseName = exerciseName
        self.weight = weight
        self.sets = sets
        self.reps = reps
        self.setWeights = setWeights
        self.setReps = setReps
    }
}
