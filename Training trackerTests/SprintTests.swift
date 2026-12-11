import Foundation
import Testing
@testable import Training_tracker

@MainActor
struct SprintTests {

    @Test func stopwatchLifecycleSplitsAndElapsedTime() {
        let stopwatch = SprintStopwatch()
        #expect(stopwatch.state == .idle)
        #expect(stopwatch.elapsedTime(at: 100) == 0)

        // Спліт або стоп у idle ігноруються
        stopwatch.recordSplit(at: 101)
        stopwatch.stop(at: 102)
        #expect(stopwatch.state == .idle)
        #expect(stopwatch.splits.isEmpty)

        stopwatch.start(at: 100.0)
        #expect(stopwatch.state == .running)
        #expect(abs(stopwatch.elapsedTime(at: 101.75) - 1.75) < 0.0001)

        stopwatch.recordSplit(at: 101.85)
        stopwatch.recordSplit(at: 103.10)
        #expect(stopwatch.splits.count == 2)
        #expect(abs(stopwatch.splits[0] - 1.85) < 0.0001)
        #expect(abs(stopwatch.splits[1] - 3.10) < 0.0001)

        stopwatch.stop(at: 104.25)
        #expect(stopwatch.state == .finished)
        #expect(abs(stopwatch.finalElapsed - 4.25) < 0.0001)
        #expect(abs(stopwatch.elapsedTime(at: 200.0) - 4.25) < 0.0001)

        stopwatch.reset()
        #expect(stopwatch.state == .idle)
        #expect(stopwatch.finalElapsed == 0)
        #expect(stopwatch.splits.isEmpty)
    }

    @Test func formatTimeFormatsSecondsAndMinutesCorrectly() {
        #expect(SprintStopwatch.formatTime(-1.5) == "00.00")
        #expect(SprintStopwatch.formatTime(4.32) == "04.32")
        #expect(SprintStopwatch.formatTime(12.05) == "12.05")
        #expect(SprintStopwatch.formatTime(65.40) == "1:05.40")
    }

    @Test func parseDecimalSupportsDotAndComma() {
        #expect(SprintStopwatch.parseDecimal("45.5") == 45.5)
        #expect(SprintStopwatch.parseDecimal("45,5") == 45.5)
        #expect(SprintStopwatch.parseDecimal("  10,25 \n") == 10.25)
        #expect(SprintStopwatch.parseDecimal("abc") == nil)
        #expect(SprintStopwatch.parseDecimal("") == nil)
    }

    @Test func sprintRecordSpeedComputesMPSAndKMH() {
        let sprint = SprintRecord(distance: 100, time: 10.0)
        #expect(abs(sprint.averageSpeedMPS - 10.0) < 0.0001)
        #expect(abs(sprint.averageSpeedKMH - 36.0) < 0.0001)

        let zeroTimeSprint = SprintRecord(distance: 30, time: 0)
        #expect(zeroTimeSprint.averageSpeedMPS == 0)
        #expect(zeroTimeSprint.averageSpeedKMH == 0)
    }
}
