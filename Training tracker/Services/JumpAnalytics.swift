import Foundation
import SwiftUI

enum CNSReadinessLevel {
    case optimal
    case normal
    case mildFatigue
    case highFatigue

    var title: String {
        switch self {
        case .optimal:
            return "Висока готовність"
        case .normal:
            return "Норма"
        case .mildFatigue:
            return "Помірна втома ЦНС"
        case .highFatigue:
            return "Втома ЦНС"
        }
    }

    var recommendation: String {
        switch self {
        case .optimal:
            return "Можна планувати максимальну інтенсивність та спринти."
        case .normal:
            return "Стабільний стан — дотримуйтесь планового навантаження."
        case .mildFatigue:
            return "Помірне зниження CMJ. Слідкуйте за відновленням."
        case .highFatigue:
            return "Суттєвий спад CMJ. Рекомендовано розвантажувальне тренування."
        }
    }

    var color: Color {
        switch self {
        case .optimal:
            return .green
        case .normal:
            return .blue
        case .mildFatigue:
            return .orange
        case .highFatigue:
            return .red
        }
    }

    var iconName: String {
        switch self {
        case .optimal:
            return "bolt.circle.fill"
        case .normal:
            return "checkmark.circle.fill"
        case .mildFatigue:
            return "exclamationmark.triangle.fill"
        case .highFatigue:
            return "battery.25percent"
        }
    }
}

struct CNSReadinessSummary {
    let level: CNSReadinessLevel
    let latestCMJ: Double
    let baselineAverage: Double
    let percentDeviation: Double
    let baselineSampleCount: Int
    let windowDays: Int
}

enum JumpAnalytics {
    static func personalRecordsByType(from records: [JumpRecord]) -> [JumpType: JumpRecord] {
        var bestByType: [JumpType: JumpRecord] = [:]
        for record in records {
            if let existing = bestByType[record.type] {
                if record.height > existing.height {
                    bestByType[record.type] = record
                }
            } else {
                bestByType[record.type] = record
            }
        }
        return bestByType
    }

    static func cnsReadiness(from records: [JumpRecord]) -> CNSReadinessSummary? {
        let cmjRecords = records
            .filter { $0.type == .contermovementJump }
            .sorted { $0.date > $1.date }

        guard let latest = cmjRecords.first else {
            return nil
        }

        let remaining = Array(cmjRecords.dropFirst())
        guard !remaining.isEmpty else {
            return nil
        }

        let thirtyDaysAgo = Calendar.current.date(byAdding: .day, value: -30, to: latest.date) ?? latest.date
        let window30 = remaining.filter { $0.date >= thirtyDaysAgo }

        let baselinePool: [JumpRecord]
        let windowDays: Int
        if !window30.isEmpty {
            baselinePool = window30
            windowDays = 30
        } else {
            baselinePool = remaining
            windowDays = 30
        }

        let average = baselinePool.reduce(0.0) { $0 + $1.height } / Double(baselinePool.count)
        guard average > 0 else { return nil }

        let deviation = ((latest.height - average) / average) * 100.0

        let level: CNSReadinessLevel
        if deviation >= 2.0 {
            level = .optimal
        } else if deviation >= -3.0 {
            level = .normal
        } else if deviation >= -7.0 {
            level = .mildFatigue
        } else {
            level = .highFatigue
        }

        return CNSReadinessSummary(
            level: level,
            latestCMJ: latest.height,
            baselineAverage: average,
            percentDeviation: deviation,
            baselineSampleCount: baselinePool.count,
            windowDays: windowDays
        )
    }
}
