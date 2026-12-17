import Foundation

struct SprintComparisonResult: Equatable {
    let primaryID: UUID
    let referenceID: UUID
    let timeDelta: Double
    let speedDeltaMPS: Double
    let percentTimeDelta: Double
    let segmentDeltas: [SprintSegmentDelta]
}
