import Foundation

struct SprintVelocityChartPoint: Identifiable, Equatable {
    let id: String
    let series: String
    let distanceMark: Double
    let speedMPS: Double
}
