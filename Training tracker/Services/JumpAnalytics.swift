import Foundation

struct JumpAnalytics {
    private init() {}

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

    /// Eccentric Utilization Ratio (EUR = CMJ / SJ)
    static func eccentricUtilizationRatio(
        from records: [JumpRecord],
        startDate: Date? = nil
    ) -> EURSummary? {
        let filtered: [JumpRecord]
        if let startDate {
            filtered = records.filter { $0.date >= startDate }
        } else {
            filtered = records
        }

        let bestCMJ = filtered
            .filter { $0.type == .contermovementJump && $0.height > 0 }
            .map(\.height)
            .max()
        let bestSJ = filtered
            .filter { $0.type == .squatJump && $0.height > 0 }
            .map(\.height)
            .max()

        guard let cmj = bestCMJ, let sj = bestSJ, sj > 0 else {
            return nil
        }

        let ratio = cmj / sj
        let percentGain = (ratio - 1.0) * 100.0

        let level: EURInterpretationLevel
        if ratio < 1.05 {
            level = .speedDeficit
        } else if ratio <= 1.15 {
            level = .balanced
        } else {
            level = .strengthDeficit
        }

        return EURSummary(
            bestCMJ: cmj,
            bestSJ: sj,
            ratio: ratio,
            percentGain: percentGain,
            level: level
        )
    }
}
