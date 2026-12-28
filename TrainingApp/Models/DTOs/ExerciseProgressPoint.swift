import Foundation

struct ExerciseProgressPoint: Identifiable, Equatable {
    let id: UUID
    let date: Date
    let workoutName: String
    let maxWeight: Double
    let totalVolume: Double
    let measurementType: ExerciseMeasurementType
    let maxTargetValue: Int
    let totalTargetValue: Int

    init(
        id: UUID,
        date: Date,
        workoutName: String,
        maxWeight: Double,
        totalVolume: Double,
        measurementType: ExerciseMeasurementType = .weightAndReps,
        maxTargetValue: Int = 0,
        totalTargetValue: Int = 0
    ) {
        self.id = id
        self.date = date
        self.workoutName = workoutName
        self.maxWeight = maxWeight
        self.totalVolume = totalVolume
        self.measurementType = measurementType
        self.maxTargetValue = maxTargetValue
        self.totalTargetValue = totalTargetValue
    }

    /// Основне значення для графіка прогресу вправи: робоча вага (кг) для вагових вправ або макс. повтори / секунди / метри для невагових.
    var primaryChartValue: Double {
        measurementType.usesWeight ? maxWeight : Double(maxTargetValue)
    }
}
