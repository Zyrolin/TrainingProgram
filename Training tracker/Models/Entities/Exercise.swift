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

    init(
        id: UUID = UUID(),
        exerciseName: String,
        weight: Double,
        sets: Int,
        reps: Int,
        setWeights: [Double]? = nil,
        setReps: [Int]? = nil
    ) {
        let resolvedSets = max(1, sets)
        self.id = id
        self.exerciseName = exerciseName
        self.weight = weight
        self.sets = resolvedSets
        self.reps = max(1, reps)
        self.setWeights = setWeights
        self.setReps = setReps
    }

    /// Масив ваг для кожного підходу (із безпечним fallback на legacy-поле `weight`).
    var resolvedSetWeights: [Double] {
        let targetCount = max(1, sets)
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

    /// Масив повторень для кожного підходу (із безпечним fallback на legacy-поле `reps`).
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

    /// Загальний тоннаж вправи як сума `вага × повтори` по всіх підходах.
    var totalVolume: Double {
        zip(resolvedSetWeights, resolvedSetReps).reduce(0.0) { partial, pair in
            partial + pair.0 * Double(pair.1)
        }
    }

    /// Максимальна робоча вага серед усіх підходів вправи.
    var maxSetWeight: Double {
        resolvedSetWeights.max() ?? weight
    }

    /// Чи однакові вага та кількість повторень у всіх підходах.
    var hasUniformSets: Bool {
        let weights = resolvedSetWeights
        let repsList = resolvedSetReps
        guard let firstWeight = weights.first, let firstReps = repsList.first else {
            return true
        }
        let sameWeights = weights.allSatisfy { abs($0 - firstWeight) < 0.0001 }
        let sameReps = repsList.allSatisfy { $0 == firstReps }
        return sameWeights && sameReps
    }

    /// Компактний рядок підходів для відображення в історії тренувань.
    var formattedSetsSummary: String {
        let weights = resolvedSetWeights
        let repsList = resolvedSetReps
        let count = max(1, weights.count)

        if hasUniformSets {
            let uniformWeight = weights.first ?? weight
            let uniformReps = repsList.first ?? max(1, reps)
            return String(format: "%.1f кг | %d×%d", uniformWeight, count, uniformReps)
        }

        if let firstWeight = weights.first,
           weights.allSatisfy({ abs($0 - firstWeight) < 0.0001 }) {
            let repsSummary = repsList.map(String.init).joined(separator: "/")
            return String(format: "%.1f кг | %@ повт.", firstWeight, repsSummary)
        }

        let pairs = zip(weights, repsList).map { pair in
            "\(Self.compactWeightString(pair.0))×\(pair.1)"
        }
        return "\(pairs.joined(separator: ", ")) кг"
    }

    private static func compactWeightString(_ value: Double) -> String {
        if value.truncatingRemainder(dividingBy: 1) == 0 {
            return String(Int(value))
        }
        return String(format: "%.1f", value)
    }
}
