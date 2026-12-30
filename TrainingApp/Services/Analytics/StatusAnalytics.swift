import Foundation

/// Аналітика для головної вкладки «Стан»: остання активність і найкращі результати.
struct StatusAnalytics {
    nonisolated static let defaultWindowDays = 7

    static func activitySummary(
        workouts: [WorkoutRecord],
        jumps: [JumpRecord],
        sprints: [SprintRecord],
        now: Date = Date(),
        windowDays: Int = StatusAnalytics.defaultWindowDays,
        calendar: Calendar = .current
    ) -> AthleteActivitySummary {
        let safeWindowDays = max(1, windowDays)
        let windowStart = calendar.date(byAdding: .day, value: -safeWindowDays, to: now) ?? now

        func isInWindow(_ date: Date) -> Bool {
            date >= windowStart && date <= now
        }

        return AthleteActivitySummary(
            lastWorkoutDate: workouts.map(\.date).max(),
            lastJumpDate: jumps.map(\.date).max(),
            lastSprintDate: sprints.map(\.date).max(),
            workoutsInWindow: workouts.filter { isInWindow($0.date) }.count,
            jumpsInWindow: jumps.filter { isInWindow($0.date) }.count,
            sprintsInWindow: sprints.filter { isInWindow($0.date) }.count,
            windowDays: safeWindowDays
        )
    }

    /// Найкращий (найшвидший) забіг для кожної дистанції.
    static func bestSprintsByDistance(from sprints: [SprintRecord]) -> [Double: SprintRecord] {
        var result: [Double: SprintRecord] = [:]
        for sprint in sprints where sprint.time > 0 {
            if let currentBest = result[sprint.distance], currentBest.time <= sprint.time {
                continue
            }
            result[sprint.distance] = sprint
        }
        return result
    }

    /// Дистанції для блоку рекордів спринтів: базові + усі дистанції, на яких є записи.
    static func personalRecordDistances(
        for bestSprints: [Double: SprintRecord],
        baseDistances: [Double] = [10, 30, 60, 100]
    ) -> [Double] {
        Array(Set(baseDistances).union(bestSprints.keys)).sorted()
    }

    // MARK: - Інтегральна готовність атлета (Сон + ВСР/ЧСС + ЦНС + Навантаження)

    static func readinessAssessment(
        workouts: [WorkoutRecord],
        jumps: [JumpRecord],
        sprints: [SprintRecord],
        recoverySnapshot: HealthKitRecoverySnapshot?,
        days: Int = StatusAnalytics.defaultWindowDays,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> AthleteReadinessAssessment {
        let safeDays = max(1, min(30, days))
        let todayStart = calendar.startOfDay(for: now)
        let windowStart = calendar.date(byAdding: .day, value: -(safeDays - 1), to: todayStart) ?? todayStart

        let baselineHRV = recoverySnapshot?.baselineHRVms ?? 55.0
        let baselineRHR = recoverySnapshot?.baselineRestingHRBpm ?? 60.0

        var points: [DailyReadinessPoint] = []
        points.reserveCapacity(safeDays)

        for offset in 0..<safeDays {
            guard let dayStart = calendar.date(byAdding: .day, value: offset, to: windowStart),
                  let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) else {
                continue
            }

            let dayRecovery = recoverySnapshot?.metrics(on: dayStart, calendar: calendar)
            let sleepScore = dayRecovery?.sleepHours.flatMap { hours -> Int? in
                guard hours > 0 else { return nil }
                return Self.scoreSleep(hours: hours, deepAndRemHours: dayRecovery?.deepAndRemHours)
            }
            let recoveryScore = Self.scorePhysiologicalRecovery(
                hrvMs: dayRecovery?.hrvSDNNms,
                baselineHRVMs: baselineHRV,
                restingHRBpm: dayRecovery?.restingHeartRateBpm,
                baselineRestingHRBpm: baselineRHR
            )

            let jumpsUpToDay = jumps.filter { $0.date < dayEnd }
            let cnsScore = JumpAnalytics.cnsReadiness(from: jumpsUpToDay).map {
                Self.scoreCNSDeviation($0.percentDeviation)
            }

            let loadScore = Self.scoreTrainingLoadBalance(
                forDayStart: dayStart,
                workouts: workouts,
                jumps: jumps,
                sprints: sprints,
                calendar: calendar
            )

            let composite = Self.combineReadinessComponents(
                sleepScore: sleepScore,
                recoveryScore: recoveryScore,
                cnsScore: cnsScore,
                loadScore: loadScore
            )

            points.append(
                DailyReadinessPoint(
                    date: dayStart,
                    readinessScore: composite,
                    sleepScore: sleepScore,
                    recoveryScore: recoveryScore,
                    cnsScore: cnsScore,
                    loadBalanceScore: loadScore,
                    sleepHours: dayRecovery?.sleepHours
                )
            )
        }

        // Для поточної оцінки використовуємо сьогоднішні показники (або свіжі дані за останні 48 год, якщо ранковий зразок ще не надійшов).
        let recentCutoff = calendar.date(byAdding: .day, value: -1, to: todayStart) ?? todayStart
        let recentPoints = points.filter { $0.date >= recentCutoff }

        let currentSleepScore = recentPoints.compactMap(\.sleepScore).last
        let currentRecoveryScore = recentPoints.compactMap(\.recoveryScore).last
        let currentCNSScore = points.last?.cnsScore
        let currentLoadScore = points.last?.loadBalanceScore ?? 85

        let overallScore = Self.combineReadinessComponents(
            sleepScore: currentSleepScore,
            recoveryScore: currentRecoveryScore,
            cnsScore: currentCNSScore,
            loadScore: currentLoadScore
        )

        return AthleteReadinessAssessment(
            overallScore: overallScore,
            level: AthleteReadinessLevel.from(score: overallScore),
            sleepComponentScore: currentSleepScore,
            recoveryComponentScore: currentRecoveryScore,
            cnsComponentScore: currentCNSScore,
            loadComponentScore: currentLoadScore,
            latestSleepHours: recoverySnapshot?.latestSleepHours,
            averageSleepHours: recoverySnapshot?.averageSleepHours,
            latestHRVms: recoverySnapshot?.latestHRVms,
            baselineHRVms: recoverySnapshot?.baselineHRVms,
            latestRestingHRBpm: recoverySnapshot?.latestRestingHRBpm,
            baselineRestingHRBpm: recoverySnapshot?.baselineRestingHRBpm,
            dailyPoints: points,
            hasHealthKitRecoveryData: recoverySnapshot?.hasAnyData == true
        )
    }

    static func scoreSleep(hours: Double, deepAndRemHours: Double? = nil) -> Int {
        let base: Double
        if hours >= 8.0 {
            base = min(96.0, 94.0 + (hours - 8.0) * 1.5)
        } else if hours >= 7.0 {
            base = 82.0 + (hours - 7.0) * 12.0
        } else if hours >= 6.0 {
            base = 65.0 + (hours - 6.0) * 17.0
        } else if hours >= 5.0 {
            base = 45.0 + (hours - 5.0) * 20.0
        } else {
            base = max(18.0, hours * 9.0)
        }

        var bonus = 0.0
        if let deepAndRemHours, hours > 0 {
            let restorativeShare = deepAndRemHours / hours
            if restorativeShare >= 0.25 {
                bonus = min(5.0, (restorativeShare - 0.20) * 25.0)
            }
        }
        return min(100, max(0, Int((base + bonus).rounded())))
    }

    static func scorePhysiologicalRecovery(
        hrvMs: Double?,
        baselineHRVMs: Double,
        restingHRBpm: Double?,
        baselineRestingHRBpm: Double
    ) -> Int? {
        var subScores: [Double] = []

        if let hrvMs, hrvMs > 0 {
            let safeBaseline = max(20.0, baselineHRVMs)
            let ratio = hrvMs / safeBaseline
            let raw = 82.0 + (ratio - 1.0) * 110.0
            subScores.append(min(100.0, max(20.0, raw)))
        }

        if let restingHRBpm, restingHRBpm > 0 {
            let safeBaseline = max(35.0, baselineRestingHRBpm)
            let delta = restingHRBpm - safeBaseline
            let raw = 85.0 - delta * 4.5
            subScores.append(min(100.0, max(20.0, raw)))
        }

        guard !subScores.isEmpty else { return nil }
        let average = subScores.reduce(0.0, +) / Double(subScores.count)
        return min(100, max(0, Int(average.rounded())))
    }

    static func scoreCNSDeviation(_ percentDeviation: Double) -> Int {
        let raw = 82.0 + percentDeviation * 3.5
        return min(100, max(22, Int(raw.rounded())))
    }

    static func scoreTrainingLoadBalance(
        forDayStart dayStart: Date,
        workouts: [WorkoutRecord],
        jumps: [JumpRecord],
        sprints: [SprintRecord],
        calendar: Calendar = .current
    ) -> Int {
        let lookbackStart = calendar.date(byAdding: .day, value: -3, to: dayStart) ?? dayStart

        let priorWorkouts = workouts.filter { $0.date >= lookbackStart && $0.date < dayStart }.count
        let priorSprintDays = Set(
            sprints
                .filter { $0.date >= lookbackStart && $0.date < dayStart }
                .map { calendar.startOfDay(for: $0.date) }
        ).count
        let priorJumpDays = Set(
            jumps
                .filter { $0.date >= lookbackStart && $0.date < dayStart }
                .map { calendar.startOfDay(for: $0.date) }
        ).count

        let acuteLoadUnits = Double(priorWorkouts) * 1.0
            + Double(priorSprintDays) * 0.85
            + Double(priorJumpDays) * 0.35

        let rawScore: Double
        if acuteLoadUnits <= 1.0 {
            rawScore = 90.0
        } else if acuteLoadUnits <= 2.2 {
            rawScore = 82.0
        } else if acuteLoadUnits <= 3.4 {
            rawScore = 68.0
        } else {
            rawScore = max(38.0, 68.0 - (acuteLoadUnits - 3.4) * 14.0)
        }

        return min(100, max(0, Int(rawScore.rounded())))
    }

    static func combineReadinessComponents(
        sleepScore: Int?,
        recoveryScore: Int?,
        cnsScore: Int?,
        loadScore: Int
    ) -> Int {
        var weightedSum = 0.0
        var totalWeight = 0.0

        if let sleepScore {
            weightedSum += Double(sleepScore) * 0.35
            totalWeight += 0.35
        }
        if let recoveryScore {
            weightedSum += Double(recoveryScore) * 0.30
            totalWeight += 0.30
        }
        if let cnsScore {
            weightedSum += Double(cnsScore) * 0.20
            totalWeight += 0.20
        }

        let loadWeight = totalWeight == 0 ? 1.0 : 0.15
        weightedSum += Double(loadScore) * loadWeight
        totalWeight += loadWeight

        guard totalWeight > 0 else { return loadScore }
        return min(100, max(0, Int((weightedSum / totalWeight).rounded())))
    }
}
