import Foundation

struct CNSReadinessSummary {
    let level: CNSReadinessLevel
    let latestCMJ: Double
    let baselineAverage: Double
    let percentDeviation: Double
    let baselineSampleCount: Int
    let windowDays: Int
}
