import Foundation

/// Зведена оцінка готовності атлета для вкладки «Стан» (інтегральний індекс 0–100, компоненти сну/ВСР/ЦНС/навантаження та 7-денний ряд для графіка).
struct AthleteReadinessAssessment: Equatable {
    let overallScore: Int
    let level: AthleteReadinessLevel
    let sleepComponentScore: Int?
    let recoveryComponentScore: Int?
    let cnsComponentScore: Int?
    let loadComponentScore: Int
    let latestSleepHours: Double?
    let averageSleepHours: Double?
    let latestHRVms: Double?
    let baselineHRVms: Double?
    let latestRestingHRBpm: Double?
    let baselineRestingHRBpm: Double?
    let dailyPoints: [DailyReadinessPoint]
    let hasHealthKitRecoveryData: Bool

    var hasSleepSeries: Bool {
        dailyPoints.contains { ($0.sleepHours ?? 0) > 0 }
    }
}
