import Foundation

/// Знімок даних сну та відновлення з Apple Здоров'я за останні дні разом із 30-денними базовими орієнтирами.
struct HealthKitRecoverySnapshot: Equatable {
    let dailyMetrics: [DailyHealthRecoveryMetrics]
    let baselineHRVms: Double?
    let baselineRestingHRBpm: Double?
    let fetchedAt: Date

    init(
        dailyMetrics: [DailyHealthRecoveryMetrics],
        baselineHRVms: Double? = nil,
        baselineRestingHRBpm: Double? = nil,
        fetchedAt: Date = Date()
    ) {
        self.dailyMetrics = dailyMetrics.sorted { $0.date < $1.date }
        self.baselineHRVms = baselineHRVms
        self.baselineRestingHRBpm = baselineRestingHRBpm
        self.fetchedAt = fetchedAt
    }

    static func empty(now: Date = Date()) -> HealthKitRecoverySnapshot {
        HealthKitRecoverySnapshot(
            dailyMetrics: [],
            baselineHRVms: nil,
            baselineRestingHRBpm: nil,
            fetchedAt: now
        )
    }

    var hasAnyData: Bool {
        dailyMetrics.contains(where: \.hasAnyMetric)
    }

    var hasSleepData: Bool {
        dailyMetrics.contains { ($0.sleepHours ?? 0) > 0 }
    }

    var latestSleepHours: Double? {
        dailyMetrics.last(where: { ($0.sleepHours ?? 0) > 0 })?.sleepHours
    }

    var averageSleepHours: Double? {
        let valid = dailyMetrics.compactMap(\.sleepHours).filter { $0 > 0 }
        guard !valid.isEmpty else { return nil }
        return valid.reduce(0.0, +) / Double(valid.count)
    }

    var latestHRVms: Double? {
        dailyMetrics.last(where: { ($0.hrvSDNNms ?? 0) > 0 })?.hrvSDNNms
    }

    var latestRestingHRBpm: Double? {
        dailyMetrics.last(where: { ($0.restingHeartRateBpm ?? 0) > 0 })?.restingHeartRateBpm
    }

    func metrics(on dayStart: Date, calendar: Calendar = .current) -> DailyHealthRecoveryMetrics? {
        dailyMetrics.first { calendar.isDate($0.date, inSameDayAs: dayStart) }
    }
}
