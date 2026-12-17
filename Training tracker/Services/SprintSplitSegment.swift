import Foundation

struct SprintSplitSegment: Identifiable, Equatable {
    let index: Int
    let startDistance: Double
    let endDistance: Double
    let cumulativeTime: Double
    let segmentDistance: Double
    let segmentTime: Double
    let speedMPS: Double
    let isFinish: Bool

    var id: Int { index }

    var speedKMH: Double {
        speedMPS * 3.6
    }

    var rangeTitle: String {
        "\(Self.formatMeters(startDistance))–\(Self.formatMeters(endDistance)) м"
    }

    static func formatMeters(_ value: Double) -> String {
        if abs(value.rounded() - value) < 0.01 {
            return String(Int(value.rounded()))
        }
        return String(format: "%.1f", value)
    }
}
