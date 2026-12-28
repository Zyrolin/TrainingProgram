import Foundation

struct BackupExerciseDTO: Codable, Equatable {
    let id: UUID
    let exerciseName: String
    let weight: Double
    let sets: Int
    let reps: Int
    let setWeights: [Double]?
    let setReps: [Int]?
    let equipmentRawValue: String?
    let measurementTypeRawValue: String?

    init(
        id: UUID,
        exerciseName: String,
        weight: Double,
        sets: Int,
        reps: Int,
        setWeights: [Double]? = nil,
        setReps: [Int]? = nil,
        equipmentRawValue: String? = nil,
        measurementTypeRawValue: String? = nil
    ) {
        self.id = id
        self.exerciseName = exerciseName
        self.weight = weight
        self.sets = sets
        self.reps = reps
        self.setWeights = setWeights
        self.setReps = setReps
        self.equipmentRawValue = equipmentRawValue
        self.measurementTypeRawValue = measurementTypeRawValue
    }
}
