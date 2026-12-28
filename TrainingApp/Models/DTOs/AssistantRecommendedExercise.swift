import Foundation

struct AssistantRecommendedExercise: Identifiable, Equatable {
    let id: UUID
    let exerciseName: String
    let category: ExerciseCategory
    let equipment: EquipmentType
    let measurementType: ExerciseMeasurementType
    let sets: Int
    let targetValue: Int
    let suggestedWeightKg: Double?
    let rationale: String

    init(
        id: UUID = UUID(),
        exerciseName: String,
        category: ExerciseCategory,
        equipment: EquipmentType,
        measurementType: ExerciseMeasurementType? = nil,
        sets: Int,
        targetValue: Int,
        suggestedWeightKg: Double? = nil,
        rationale: String
    ) {
        self.id = id
        self.exerciseName = exerciseName.trimmingCharacters(in: .whitespacesAndNewlines)
        self.category = category
        self.equipment = equipment
        let normalizedMeasurement = equipment.normalizedMeasurementType(measurementType)
        self.measurementType = normalizedMeasurement
        self.sets = min(10, max(1, sets))
        self.targetValue = normalizedMeasurement.clampTargetValue(targetValue)
        if normalizedMeasurement.usesWeight, let suggestedWeightKg, suggestedWeightKg > 0 {
            self.suggestedWeightKg = suggestedWeightKg
        } else {
            self.suggestedWeightKg = nil
        }
        self.rationale = rationale.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var formattedPrescription: String {
        let base = "\(sets) × \(targetValue) \(measurementType.targetUnitLabel)"
        if let weight = suggestedWeightKg, weight > 0 {
            return "\(base) • \(WorkoutDraftExercise.formatWeight(weight)) кг"
        }
        return base
    }

    func makeWorkoutDraftExercise(history: [WorkoutRecord] = []) -> WorkoutDraftExercise {
        if let latest = WorkoutAnalytics.latestExecutedExercise(named: exerciseName, in: history) {
            var draft = WorkoutDraftExercise(exercise: latest, overridingName: exerciseName)
            draft.setEquipmentAndMeasurement(
                equipment: equipment,
                measurementType: measurementType,
                resetTargetsToDefault: false
            )
            draft.updateSetCount(sets)
            for index in draft.setDrafts.indices {
                draft.setDrafts[index].reps = measurementType.clampTargetValue(targetValue)
            }
            if measurementType.usesWeight,
               let suggestedWeightKg,
               suggestedWeightKg > 0 {
                draft.updateSetWeight(at: 0, to: WorkoutDraftExercise.formatWeight(suggestedWeightKg))
            }
            return draft
        }

        let weightText: String
        if measurementType.usesWeight, let suggestedWeightKg, suggestedWeightKg > 0 {
            weightText = WorkoutDraftExercise.formatWeight(suggestedWeightKg)
        } else {
            weightText = ""
        }

        return WorkoutDraftExercise(
            name: exerciseName,
            equipment: equipment,
            measurementType: measurementType,
            setDrafts: WorkoutDraftExercise.makeUniformSetDrafts(
                weightInput: weightText,
                sets: sets,
                reps: targetValue,
                measurementType: measurementType
            )
        )
    }

    func makeTemplateExercise(history: [WorkoutRecord] = []) -> Exercise {
        let resolvedWeight: Double
        if measurementType.usesWeight {
            if let suggestedWeightKg, suggestedWeightKg > 0 {
                resolvedWeight = suggestedWeightKg
            } else if let latest = WorkoutAnalytics.latestExecutedExercise(named: exerciseName, in: history),
                      latest.maxSetWeight > 0 {
                resolvedWeight = latest.maxSetWeight
            } else {
                resolvedWeight = 0.0
            }
        } else {
            resolvedWeight = 0.0
        }

        let setWeights = Array(repeating: resolvedWeight, count: sets)
        let setReps = Array(repeating: targetValue, count: sets)
        return Exercise(
            exerciseName: exerciseName,
            weight: resolvedWeight,
            sets: sets,
            reps: targetValue,
            setWeights: setWeights,
            setReps: setReps,
            equipment: equipment,
            measurementType: measurementType
        )
    }
}
