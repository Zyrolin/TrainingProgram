import Foundation

struct SprintAnalytics {
    private init() {}

    static func buildSegments(for record: SprintRecord) -> [SprintSplitSegment] {
        buildSegments(
            totalDistance: record.distance,
            totalTime: record.time,
            splits: record.splits,
            splitDistances: record.splitDistances
        )
    }

    static func buildSegments(
        totalDistance: Double,
        totalTime: Double,
        splits: [Double],
        splitDistances: [Double]? = nil
    ) -> [SprintSplitSegment] {
        guard totalDistance > 0, totalTime > 0 else { return [] }

        let hasPairedMarks = splitDistances?.count == splits.count
        let rawPairs: [(time: Double, mark: Double?)] = splits.enumerated().map { index, time in
            let mark = hasPairedMarks ? splitDistances?[index] : nil
            return (time, mark)
        }
        let sortedPairs = rawPairs.sorted { $0.time < $1.time }

        var validTimes: [Double] = []
        var pairedMarks: [Double] = []
        var allMarksPresent = true
        var lastTime = 0.0

        for pair in sortedPairs {
            guard pair.time > lastTime + 0.0001, pair.time < totalTime - 0.0001 else {
                continue
            }
            validTimes.append(pair.time)
            lastTime = pair.time
            if let mark = pair.mark {
                pairedMarks.append(mark)
            } else {
                allMarksPresent = false
            }
        }

        let resolvedMarks: [Double]
        if !validTimes.isEmpty,
           allMarksPresent,
           pairedMarks.count == validTimes.count,
           areValidIncreasingMarks(pairedMarks, totalDistance: totalDistance) {
            resolvedMarks = pairedMarks
        } else {
            let segmentCount = validTimes.count + 1
            resolvedMarks = (0..<validTimes.count).map { index in
                totalDistance * Double(index + 1) / Double(segmentCount)
            }
        }

        var segments: [SprintSplitSegment] = []
        segments.reserveCapacity(validTimes.count + 1)

        var previousDistance = 0.0
        var previousTime = 0.0

        for index in 0..<validTimes.count {
            let endDistance = resolvedMarks[index]
            let cumulativeTime = validTimes[index]
            let segDist = endDistance - previousDistance
            let segTime = cumulativeTime - previousTime
            guard segDist > 0, segTime > 0 else { continue }

            segments.append(
                SprintSplitSegment(
                    index: index + 1,
                    startDistance: previousDistance,
                    endDistance: endDistance,
                    cumulativeTime: cumulativeTime,
                    segmentDistance: segDist,
                    segmentTime: segTime,
                    speedMPS: segDist / segTime,
                    isFinish: false
                )
            )
            previousDistance = endDistance
            previousTime = cumulativeTime
        }

        let finalDist = totalDistance - previousDistance
        let finalTime = totalTime - previousTime
        if finalDist > 0, finalTime > 0 {
            segments.append(
                SprintSplitSegment(
                    index: segments.count + 1,
                    startDistance: previousDistance,
                    endDistance: totalDistance,
                    cumulativeTime: totalTime,
                    segmentDistance: finalDist,
                    segmentTime: finalTime,
                    speedMPS: finalDist / finalTime,
                    isFinish: true
                )
            )
        }

        return segments
    }

    static func peakSegment(in segments: [SprintSplitSegment]) -> SprintSplitSegment? {
        segments.max { $0.speedMPS < $1.speedMPS }
    }

    static func velocityProfilePoints(
        for segments: [SprintSplitSegment],
        series: String
    ) -> [SprintVelocityChartPoint] {
        guard !segments.isEmpty else { return [] }
        var points: [SprintVelocityChartPoint] = [
            SprintVelocityChartPoint(
                id: "\(series)-0",
                series: series,
                distanceMark: 0,
                speedMPS: 0
            )
        ]
        for segment in segments {
            points.append(
                SprintVelocityChartPoint(
                    id: "\(series)-\(segment.index)",
                    series: series,
                    distanceMark: segment.endDistance,
                    speedMPS: segment.speedMPS
                )
            )
        }
        return points
    }

    static func compare(
        primary: SprintRecord,
        against reference: SprintRecord
    ) -> SprintComparisonResult? {
        guard primary.distance > 0,
              reference.distance > 0,
              primary.time > 0,
              reference.time > 0,
              abs(primary.distance - reference.distance) < 0.05 else {
            return nil
        }

        let timeDelta = primary.time - reference.time
        let speedDelta = primary.averageSpeedMPS - reference.averageSpeedMPS
        let percentTimeDelta = ((primary.time - reference.time) / reference.time) * 100.0

        let primarySegments = buildSegments(for: primary)
        let referenceSegments = buildSegments(for: reference)

        var segmentDeltas: [SprintSegmentDelta] = []
        if primarySegments.count == referenceSegments.count,
           primarySegments.count > 1 {
            let boundariesMatch = zip(primarySegments, referenceSegments).allSatisfy { lhs, rhs in
                abs(lhs.startDistance - rhs.startDistance) < 0.05 &&
                abs(lhs.endDistance - rhs.endDistance) < 0.05
            }

            if boundariesMatch {
                segmentDeltas = zip(primarySegments, referenceSegments).map { lhs, rhs in
                    SprintSegmentDelta(
                        index: lhs.index,
                        rangeTitle: lhs.rangeTitle,
                        primarySegmentTime: lhs.segmentTime,
                        referenceSegmentTime: rhs.segmentTime,
                        timeDelta: lhs.segmentTime - rhs.segmentTime,
                        primarySpeedMPS: lhs.speedMPS,
                        referenceSpeedMPS: rhs.speedMPS,
                        speedDeltaMPS: lhs.speedMPS - rhs.speedMPS
                    )
                }
            }
        }

        return SprintComparisonResult(
            primaryID: primary.id,
            referenceID: reference.id,
            timeDelta: timeDelta,
            speedDeltaMPS: speedDelta,
            percentTimeDelta: percentTimeDelta,
            segmentDeltas: segmentDeltas
        )
    }

    static func parseSplitDistanceMarks(
        _ input: String,
        expectedCount: Int,
        totalDistance: Double
    ) -> [Double]? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, expectedCount > 0, totalDistance > 0 else {
            return nil
        }

        let rawTokens: [String]
        if trimmed.contains(";") {
            rawTokens = trimmed
                .split(separator: ";")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        } else if trimmed.contains(where: \.isWhitespace) {
            rawTokens = trimmed
                .components(separatedBy: .whitespacesAndNewlines)
                .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: ",;")) }
                .filter { !$0.isEmpty }
        } else {
            rawTokens = trimmed
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        }

        guard rawTokens.count == expectedCount else { return nil }

        var marks: [Double] = []
        marks.reserveCapacity(expectedCount)
        for token in rawTokens {
            guard let parsed = SprintStopwatch.parseDecimal(token) else {
                return nil
            }
            marks.append(parsed)
        }

        guard areValidIncreasingMarks(marks, totalDistance: totalDistance) else {
            return nil
        }
        return marks
    }

    static func areValidIncreasingMarks(_ marks: [Double], totalDistance: Double) -> Bool {
        guard !marks.isEmpty, totalDistance > 0 else { return false }
        var previous = 0.0
        for mark in marks {
            guard mark.isFinite, mark > previous + 0.0001, mark < totalDistance - 0.0001 else {
                return false
            }
            previous = mark
        }
        return true
    }
}
