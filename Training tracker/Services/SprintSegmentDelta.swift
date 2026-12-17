import Foundation

struct SprintSegmentDelta: Identifiable, Equatable {
    let index: Int
    let rangeTitle: String
    let primarySegmentTime: Double
    let referenceSegmentTime: Double
    let timeDelta: Double
    let primarySpeedMPS: Double
    let referenceSpeedMPS: Double
    let speedDeltaMPS: Double

    var id: Int { index }
}
