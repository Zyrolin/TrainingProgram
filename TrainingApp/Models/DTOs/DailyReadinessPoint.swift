import Foundation

/// Точка щоденної готовності атлета (0...100) для візуальної діаграми на вкладці «Стан».
struct DailyReadinessPoint: Identifiable, Equatable {
    var id: Date { date }

    let date: Date
    let readinessScore: Int
    let level: AthleteReadinessLevel
    let sleepScore: Int?
    let recoveryScore: Int?
    let cnsScore: Int?
    let loadBalanceScore: Int
    let sleepHours: Double?

    init(
        date: Date,
        readinessScore: Int,
        sleepScore: Int? = nil,
        recoveryScore: Int? = nil,
        cnsScore: Int? = nil,
        loadBalanceScore: Int,
        sleepHours: Double? = nil
    ) {
        let clamped = min(100, max(0, readinessScore))
        self.date = date
        self.readinessScore = clamped
        self.level = AthleteReadinessLevel.from(score: clamped)
        self.sleepScore = sleepScore.map { min(100, max(0, $0)) }
        self.recoveryScore = recoveryScore.map { min(100, max(0, $0)) }
        self.cnsScore = cnsScore.map { min(100, max(0, $0)) }
        self.loadBalanceScore = min(100, max(0, loadBalanceScore))
        self.sleepHours = sleepHours
    }
}
