import Foundation

struct JumpAnalytics {
    private init() {}

    /// Визначає особисті рекорди (PR) за ідентифікатором виду стрибка через поліморфний `JumpProtocol`:
    /// для стрибків із `RSIMeasurableJump` пріоритетно порівнюється `RSI` (а якщо записів із часом контакту ще немає — висота `см`),
    /// для решти стрибків — висота (`см`).
    static func personalRecordsByJumpID(
        from records: [JumpRecord],
        registeredJumps: [any JumpProtocol] = JumpRegistry.allJumps
    ) -> [String: JumpRecord] {
        var groupedByID: [String: (jump: any JumpProtocol, records: [JumpRecord])] = [:]
        for record in records {
            let jump = record.jumpDefinition(in: registeredJumps)
            if groupedByID[jump.id] != nil {
                groupedByID[jump.id]?.records.append(record)
            } else {
                groupedByID[jump.id] = (jump, [record])
            }
        }

        var bestRecordByID: [String: JumpRecord] = [:]
        for (jumpID, entry) in groupedByID {
            let jump = entry.jump
            let candidates = entry.records

            if let rsiJump = jump as? any RSIMeasurableJump {
                let withRSI = candidates.compactMap { record -> (JumpRecord, Double)? in
                    guard let rsi = rsiJump.rsi(for: record) else { return nil }
                    return (record, rsi)
                }
                if let bestRSIEntry = withRSI.max(by: { $0.1 < $1.1 }) {
                    bestRecordByID[jumpID] = bestRSIEntry.0
                    continue
                }
            }

            if let bestHeightRecord = candidates
                .filter({ $0.height > 0 })
                .max(by: { $0.height < $1.height }) {
                bestRecordByID[jumpID] = bestHeightRecord
            }
        }

        return bestRecordByID
    }

    static func personalRecordsByType(from records: [JumpRecord]) -> [JumpType: JumpRecord] {
        let bestByID = personalRecordsByJumpID(from: records)
        var bestByType: [JumpType: JumpRecord] = [:]
        for jump in JumpRegistry.allJumps {
            if let record = bestByID[jump.id] {
                bestByType[jump.legacyJumpType] = record
            }
        }
        return bestByType
    }

    static func cnsReadiness(from records: [JumpRecord]) -> CNSReadinessSummary? {
        let cmjRecords = records
            .filter { $0.jumpDefinition.isCountermovementJump }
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
            .filter { $0.jumpDefinition.isCountermovementJump && $0.height > 0 }
            .map(\.height)
            .max()
        let bestSJ = filtered
            .filter { $0.jumpDefinition.isSquatJump && $0.height > 0 }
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
