import Foundation

/// Добові показники сну та відновлення з Apple Здоров'я (`HealthKit`), прив'язані до початку календарного дня.
struct DailyHealthRecoveryMetrics: Identifiable, Equatable {
    var id: Date { date }

    let date: Date
    let sleepHours: Double?
    let deepAndRemHours: Double?
    let hrvSDNNms: Double?
    let restingHeartRateBpm: Double?

    init(
        date: Date,
        sleepHours: Double? = nil,
        deepAndRemHours: Double? = nil,
        hrvSDNNms: Double? = nil,
        restingHeartRateBpm: Double? = nil
    ) {
        self.date = date
        self.sleepHours = sleepHours
        self.deepAndRemHours = deepAndRemHours
        self.hrvSDNNms = hrvSDNNms
        self.restingHeartRateBpm = restingHeartRateBpm
    }

    var hasAnyMetric: Bool {
        sleepHours != nil || hrvSDNNms != nil || restingHeartRateBpm != nil
    }
}
