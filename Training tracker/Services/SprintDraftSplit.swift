import Foundation

struct SprintDraftSplit: Identifiable, Equatable {
    let id: UUID
    var cumulativeTime: Double
    var distanceMark: Double?

    init(
        id: UUID = UUID(),
        cumulativeTime: Double,
        distanceMark: Double? = nil
    ) {
        self.id = id
        self.cumulativeTime = cumulativeTime
        self.distanceMark = distanceMark
    }

    static func from(splits: [Double], splitDistances: [Double]?) -> [SprintDraftSplit] {
        let hasMatchingDistances = splitDistances?.count == splits.count
        let paired: [SprintDraftSplit] = splits.enumerated().map { index, time in
            let distance = hasMatchingDistances ? splitDistances?[index] : nil
            return SprintDraftSplit(cumulativeTime: time, distanceMark: distance)
        }
        return paired.sorted { $0.cumulativeTime < $1.cumulativeTime }
    }

    static func extractArrays(from drafts: [SprintDraftSplit]) -> (splits: [Double], splitDistances: [Double]?) {
        let sorted = drafts.sorted { $0.cumulativeTime < $1.cumulativeTime }
        let times = sorted.map(\.cumulativeTime)
        let marks = sorted.compactMap(\.distanceMark)
        if !times.isEmpty && marks.count == times.count {
            return (times, marks)
        }
        return (times, nil)
    }
}
