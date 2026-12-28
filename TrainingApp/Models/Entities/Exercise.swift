import Foundation
import SwiftData

@Model
class Exercise {
    var id: UUID
    var exerciseName: String
    var weight: Double
    var sets: Int
    var reps: Int
    var setWeights: [Double]? = nil
    var setReps: [Int]? = nil
    var equipmentRawValue: String? = nil
    var measurementTypeRawValue: String? = nil

    init(
        id: UUID = UUID(),
        exerciseName: String,
        weight: Double,
        sets: Int,
        reps: Int,
        setWeights: [Double]? = nil,
        setReps: [Int]? = nil,
        equipment: EquipmentType? = nil,
        measurementType: ExerciseMeasurementType? = nil
    ) {
        let resolvedSets = max(1, sets)
        self.id = id
        self.exerciseName = exerciseName
        self.weight = weight
        self.sets = resolvedSets
        self.reps = max(1, reps)
        self.setWeights = setWeights
        self.setReps = setReps

        if let equipment {
            self.equipmentRawValue = equipment.rawValue
            if let measurementType {
                self.measurementTypeRawValue = equipment.normalizedMeasurementType(measurementType).rawValue
            } else {
                self.measurementTypeRawValue = nil
            }
        } else {
            self.equipmentRawValue = nil
            self.measurementTypeRawValue = measurementType?.rawValue
        }
    }

    /// Обладнання вправи (зі збереженого поля або fallback на вбудований каталог / штангу для старих записів).
    var resolvedEquipment: EquipmentType {
        if let raw = equipmentRawValue, let decoded = EquipmentType(rawValue: raw) {
            return decoded
        }
        return ExerciseCatalog.builtInItem(named: exerciseName)?.equipment ?? .barbell
    }

    /// Тип вимірювання вправи з урахуванням допустимих комбінацій обладнання та зворотної сумісності старих записів.
    var resolvedMeasurementType: ExerciseMeasurementType {
        let equipment = resolvedEquipment
        if let raw = measurementTypeRawValue, let decoded = ExerciseMeasurementType(rawValue: raw) {
            if equipmentRawValue != nil {
                return equipment.normalizedMeasurementType(decoded)
            }
            return decoded
        }

        let hasPositiveWeight = weight > 0 || (setWeights?.contains(where: { $0 > 0 }) == true)
        let catalogMeasurement = ExerciseCatalog.builtInItem(named: exerciseName)?.measurementType

        if hasPositiveWeight {
            if let catalogMeasurement, catalogMeasurement.usesWeight {
                return equipment.normalizedMeasurementType(catalogMeasurement)
            }
            if equipment.isAllowed(.weightAndReps) {
                return .weightAndReps
            }
        }

        if let catalogMeasurement {
            return equipment.normalizedMeasurementType(catalogMeasurement)
        }
        return .weightAndReps
    }

    /// Масив ваг для кожного підходу (із безпечним fallback на legacy-поле `weight`).
    var resolvedSetWeights: [Double] {
        let targetCount = max(1, sets)
        guard resolvedMeasurementType.usesWeight else {
            return Array(repeating: 0.0, count: targetCount)
        }
        guard let stored = setWeights, !stored.isEmpty else {
            return Array(repeating: weight, count: targetCount)
        }
        if stored.count == targetCount {
            return stored
        }
        if stored.count > targetCount {
            return Array(stored.prefix(targetCount))
        }
        let fallback = stored.last ?? weight
        return stored + Array(repeating: fallback, count: targetCount - stored.count)
    }

    /// Масив цільових показників (повторів / секунд / метрів) для кожного підходу.
    var resolvedSetReps: [Int] {
        let targetCount = max(1, sets)
        let defaultReps = max(1, reps)
        guard let stored = setReps, !stored.isEmpty else {
            return Array(repeating: defaultReps, count: targetCount)
        }
        let sanitized = stored.map { max(1, $0) }
        if sanitized.count == targetCount {
            return sanitized
        }
        if sanitized.count > targetCount {
            return Array(sanitized.prefix(targetCount))
        }
        let fallback = sanitized.last ?? defaultReps
        return sanitized + Array(repeating: fallback, count: targetCount - sanitized.count)
    }

    /// Тоннаж вправи в кілограмах (розраховується лише для вагових вправ).
    var totalVolume: Double {
        let measurement = resolvedMeasurementType
        guard measurement.usesWeight else { return 0.0 }
        return zip(resolvedSetWeights, resolvedSetReps).reduce(0.0) { partial, pair in
            partial + measurement.setTonnage(weight: pair.0, targetValue: pair.1)
        }
    }

    /// Максимальна робоча вага серед усіх підходів (0 для невагових вправ).
    var maxSetWeight: Double {
        guard resolvedMeasurementType.usesWeight else { return 0.0 }
        return resolvedSetWeights.max() ?? weight
    }

    /// Максимальний цільовий показник (повтори / секунди / метри) за один підхід.
    var maxSetTargetValue: Int {
        resolvedSetReps.max() ?? max(1, reps)
    }

    /// Сума цільових показників (повторів / секунд / метрів) по всіх підходах.
    var totalTargetValue: Int {
        resolvedSetReps.reduce(0, +)
    }

    /// Чи однакові показники у всіх підходах.
    var hasUniformSets: Bool {
        let repsList = resolvedSetReps
        guard let firstReps = repsList.first else { return true }
        let sameReps = repsList.allSatisfy { $0 == firstReps }
        guard resolvedMeasurementType.usesWeight else {
            return sameReps
        }
        let weights = resolvedSetWeights
        guard let firstWeight = weights.first else { return sameReps }
        let sameWeights = weights.allSatisfy { abs($0 - firstWeight) < 0.0001 }
        return sameWeights && sameReps
    }

    /// Компактний рядок підходів для відображення в історії тренувань, адаптований до одиниць виміру.
    var formattedSetsSummary: String {
        let measurement = resolvedMeasurementType
        let repsList = resolvedSetReps
        let count = max(1, repsList.count)
        let unit = measurement.targetUnitLabel

        if !measurement.usesWeight {
            if hasUniformSets {
                let uniformTarget = repsList.first ?? max(1, reps)
                return "\(count)×\(uniformTarget) \(unit)"
            }
            let joined = repsList.map(String.init).joined(separator: "/")
            return "\(joined) \(unit)"
        }

        let weights = resolvedSetWeights

        if hasUniformSets {
            let uniformWeight = weights.first ?? weight
            let uniformTarget = repsList.first ?? max(1, reps)
            if measurement == .weightAndReps {
                return String(format: "%.1f кг | %d×%d", uniformWeight, count, uniformTarget)
            }
            return String(format: "%.1f кг | %d×%d %@", uniformWeight, count, uniformTarget, unit)
        }

        if let firstWeight = weights.first,
           weights.allSatisfy({ abs($0 - firstWeight) < 0.0001 }) {
            let targetsSummary = repsList.map(String.init).joined(separator: "/")
            return String(format: "%.1f кг | %@ %@", firstWeight, targetsSummary, unit)
        }

        let pairs = zip(weights, repsList).map { pair in
            "\(Self.compactWeightString(pair.0))×\(pair.1)"
        }
        if measurement == .weightAndReps {
            return "\(pairs.joined(separator: ", ")) кг"
        }
        return "\(pairs.joined(separator: ", ")) кг×\(unit)"
    }

    private static func compactWeightString(_ value: Double) -> String {
        if value.truncatingRemainder(dividingBy: 1) == 0 {
            return String(Int(value))
        }
        return String(format: "%.1f", value)
    }
}
