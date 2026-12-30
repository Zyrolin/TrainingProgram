import Foundation
import SwiftData
import Testing
@testable import Training_tracker

@MainActor
struct SprintTests {

    @Test func stopwatchLifecycleSplitsElapsedTimeAndUnifiedIntervalStopAndReset() {
        let stopwatch = SprintStopwatch()
        #expect(stopwatch.state == .idle)
        #expect(!stopwatch.isRunning)
        #expect(stopwatch.elapsedTime(at: 100) == 0)
        #expect(stopwatch.stopAndReset(minimumInterval: 0.01, at: 101) == nil)

        // Спліт або стоп у idle ігноруються
        stopwatch.recordSplit(at: 101)
        stopwatch.stop(at: 102)
        #expect(stopwatch.state == .idle)
        #expect(stopwatch.splits.isEmpty)

        stopwatch.start(at: 100.0)
        #expect(stopwatch.state == .running)
        #expect(stopwatch.isRunning)
        #expect(abs(stopwatch.elapsedTime(at: 101.75) - 1.75) < 0.0001)

        stopwatch.recordSplit(at: 101.85)
        stopwatch.recordSplit(at: 103.10)
        #expect(stopwatch.splits.count == 2)
        #expect(abs(stopwatch.splits[0] - 1.85) < 0.0001)
        #expect(abs(stopwatch.splits[1] - 3.10) < 0.0001)

        stopwatch.stop(at: 104.25)
        #expect(stopwatch.state == .finished)
        #expect(!stopwatch.isRunning)
        #expect(abs(stopwatch.finalElapsed - 4.25) < 0.0001)
        #expect(abs(stopwatch.elapsedTime(at: 200.0) - 4.25) < 0.0001)

        stopwatch.reset()
        #expect(stopwatch.state == .idle)
        #expect(stopwatch.finalElapsed == 0)
        #expect(stopwatch.splits.isEmpty)

        // Спільний режим інтервалу «Відрив → Приземлення» для стрибків через SprintStopwatch
        stopwatch.start(at: 250.000)
        let flightInterval = stopwatch.stopAndReset(minimumInterval: 0.01, at: 250.542)
        #expect(flightInterval != nil)
        #expect(abs((flightInterval ?? 0) - 0.542) < 0.0001)
        #expect(SprintStopwatch.formatPreciseSeconds(flightInterval ?? 0) == "0.542")
        #expect(stopwatch.state == .idle)
        #expect(!stopwatch.isRunning)

        // Захист мінімального інтервалу при миттєвому подвійному натисканні
        stopwatch.start(at: 300.0)
        let clampedInterval = stopwatch.stopAndReset(minimumInterval: 0.01, at: 300.001)
        #expect(clampedInterval == 0.01)
    }

    @Test func formatTimeFormatsSecondsAndMinutesCorrectly() {
        #expect(SprintStopwatch.formatTime(-1.5) == "00.00")
        #expect(SprintStopwatch.formatTime(4.32) == "04.32")
        #expect(SprintStopwatch.formatTime(12.05) == "12.05")
        #expect(SprintStopwatch.formatTime(65.40) == "1:05.40")
        #expect(SprintStopwatch.formatPreciseSeconds(0.54) == "0.540")
        #expect(SprintStopwatch.formatPreciseSeconds(-2.0) == "0.000")
        #expect(SprintMeasurementMode.allCases == [.manual, .stopwatch, .video])
        #expect(SprintMeasurementMode.allCases.map(\.rawValue) == ["Ручний", "Секундомір", "Відео"])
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

    @Test func sprintVideoAnalyzerStepsFramesComputesSplitsAndValidatesMarkerOrder() {
        let analyzer = SprintVideoAnalyzer()
        #expect(!analyzer.hasVideo)
        #expect(!analyzer.addSplitAtCurrentFrame())

        // Налаштовуємо віртуальний таймлайн 10 с із частотою 100 к/с (1 кадр = 0.01 с)
        analyzer.scrubber.configureTimelineForTesting(durationSeconds: 10.0, frameRate: 100.0)
        #expect(analyzer.hasVideo)
        #expect(analyzer.scrubber.totalFramesEstimate == 1000)

        // Перевірка покадрових кроків та обмеження меж [0, duration]
        analyzer.stepFrames(-5)
        #expect(analyzer.currentTimeSeconds == 0)

        analyzer.seek(to: 1.20)
        #expect(analyzer.scrubber.currentFrameIndex == 120)
        analyzer.markStart()
        #expect(abs((analyzer.startTime ?? 0) - 1.20) < 0.0001)

        // Додаємо проміжні спліти не по порядку (3.00 с на 20 м, потім 3.00 с дублікат, потім 4.25 с -> 3.05 с? Ні: 3.00 та 4.25)
        analyzer.seek(to: 4.25) // +3.05 с від старту
        #expect(analyzer.addSplitAtCurrentFrame())
        #expect(!analyzer.addSplitAtCurrentFrame()) // повтор на тому самому кадрі ігнорується

        analyzer.seek(to: 3.00) // +1.80 с від старту
        #expect(analyzer.addSplitAtCurrentFrame())
        #expect(analyzer.splitTimestamps.count == 2)
        #expect(abs(analyzer.splitTimestamps[0] - 3.00) < 0.0001)
        #expect(abs(analyzer.splitTimestamps[1] - 4.25) < 0.0001)

        // Крокуємо вперед на +240 кадрів (від 3.00 с до 5.40 с -> загальний час 4.20 с)
        analyzer.stepFrames(240)
        #expect(abs(analyzer.currentTimeSeconds - 5.40) < 0.0001)
        analyzer.markFinish()

        #expect(analyzer.validationErrorMessage == nil)
        #expect(abs((analyzer.totalElapsedTime ?? 0) - 4.20) < 0.0001)
        #expect(analyzer.relativeSplits.count == 2)
        #expect(abs(analyzer.relativeSplits[0] - 1.80) < 0.0001)
        #expect(abs(analyzer.relativeSplits[1] - 3.05) < 0.0001)

        // Інтеграція з SprintAnalytics для 30 м за 4.20 с
        let segments = SprintAnalytics.buildSegments(
            totalDistance: 30,
            totalTime: analyzer.totalElapsedTime ?? 0,
            splits: analyzer.relativeSplits,
            splitDistances: nil
        )
        #expect(segments.count == 3)
        #expect(segments[2].rangeTitle == "20–30 м")
        #expect(abs(segments[2].segmentTime - 1.15) < 0.0001)

        // Видалення одного спліту
        analyzer.removeSplit(at: 0)
        #expect(analyzer.relativeSplits.count == 1)
        #expect(abs(analyzer.relativeSplits[0] - 3.05) < 0.0001)

        // Перевірка помилок порядку маркерів (фініш раніше за спліт або старт)
        analyzer.seek(to: 4.00) // раніше за спліт 4.25 с
        analyzer.markFinish()
        #expect(analyzer.validationErrorMessage != nil)
        #expect(analyzer.totalElapsedTime == nil)

        analyzer.clearSplits()
        analyzer.seek(to: 1.00) // раніше за старт 1.20 с
        analyzer.markFinish()
        #expect(analyzer.validationErrorMessage != nil)
        #expect(analyzer.totalElapsedTime == nil)

        analyzer.resetAll()
        #expect(!analyzer.hasVideo)
        #expect(analyzer.startTime == nil)
        #expect(analyzer.finishTime == nil)
        #expect(analyzer.splitTimestamps.isEmpty)
    }

    @Test func buildSegmentsDividesDistanceEquallyWhenSplitDistancesOmitted() {
        // 30 м за 4.20 с із двома сплітами (1.80 с, 3.05 с) -> три рівні відрізки по 10 м
        let record = SprintRecord(
            distance: 30,
            time: 4.20,
            splits: [1.80, 3.05],
            splitDistances: nil
        )

        let segments = SprintAnalytics.buildSegments(for: record)
        #expect(segments.count == 3)

        #expect(segments[0].rangeTitle == "0–10 м")
        #expect(abs(segments[0].segmentTime - 1.80) < 0.0001)
        #expect(abs(segments[0].speedMPS - (10.0 / 1.80)) < 0.0001)

        #expect(segments[1].rangeTitle == "10–20 м")
        #expect(abs(segments[1].segmentTime - 1.25) < 0.0001)
        #expect(abs(segments[1].speedMPS - 8.0) < 0.0001)

        #expect(segments[2].rangeTitle == "20–30 м")
        #expect(abs(segments[2].segmentTime - 1.15) < 0.0001)
        #expect(abs(segments[2].speedMPS - (10.0 / 1.15)) < 0.0001)
        #expect(segments[2].isFinish == true)

        let peak = SprintAnalytics.peakSegment(in: segments)
        #expect(peak?.index == 3)

        let profilePoints = SprintAnalytics.velocityProfilePoints(for: segments, series: "Цей забіг")
        #expect(profilePoints.count == 4)
        #expect(profilePoints[0].distanceMark == 0)
        #expect(profilePoints[0].speedMPS == 0)
        #expect(profilePoints[3].distanceMark == 30)
    }

    @Test func buildSegmentsUsesExplicitSplitDistancesAndFallsBackWhenInvalid() {
        // 60 м із нерівними відмітками 10 м та 30 м
        let customMarksRecord = SprintRecord(
            distance: 60,
            time: 7.40,
            splits: [1.80, 4.10],
            splitDistances: [10, 30]
        )
        let customSegments = SprintAnalytics.buildSegments(for: customMarksRecord)
        #expect(customSegments.count == 3)
        #expect(customSegments[0].rangeTitle == "0–10 м")
        #expect(abs(customSegments[0].segmentDistance - 10) < 0.0001)
        #expect(customSegments[1].rangeTitle == "10–30 м")
        #expect(abs(customSegments[1].segmentDistance - 20) < 0.0001)
        #expect(abs(customSegments[1].segmentTime - 2.30) < 0.0001)
        #expect(customSegments[2].rangeTitle == "30–60 м")
        #expect(abs(customSegments[2].segmentDistance - 30) < 0.0001)
        #expect(abs(customSegments[2].segmentTime - 3.30) < 0.0001)

        // Некоректні відмітки (не зростають або >= дистанції) -> автоматичний рівний поділ
        let invalidMarksSegments = SprintAnalytics.buildSegments(
            totalDistance: 30,
            totalTime: 4.20,
            splits: [1.80, 3.00],
            splitDistances: [20, 15]
        )
        #expect(invalidMarksSegments.count == 3)
        #expect(invalidMarksSegments[0].rangeTitle == "0–10 м")
        #expect(invalidMarksSegments[1].rangeTitle == "10–20 м")
        #expect(invalidMarksSegments[2].rangeTitle == "20–30 м")
    }

    @Test func compareComputesOverallAndPerSegmentDeltasForSameDistance() {
        let referencePR = SprintRecord(
            distance: 30,
            time: 4.00,
            splits: [1.75, 2.90],
            splitDistances: [10, 20]
        )
        let currentRun = SprintRecord(
            distance: 30,
            time: 4.20,
            splits: [1.85, 3.05] // рівний поділ теж дасть 10 м і 20 м
        )

        let comparison = SprintAnalytics.compare(primary: currentRun, against: referencePR)
        #expect(comparison != nil)
        #expect(abs((comparison?.timeDelta ?? 0) - 0.20) < 0.0001)
        #expect(abs((comparison?.percentTimeDelta ?? 0) - 5.0) < 0.0001)
        #expect((comparison?.speedDeltaMPS ?? 0) < 0)
        #expect(comparison?.segmentDeltas.count == 3)
        #expect(abs((comparison?.segmentDeltas[0].timeDelta ?? 0) - 0.10) < 0.0001)
        #expect(abs((comparison?.segmentDeltas[1].timeDelta ?? 0) - 0.05) < 0.0001)
        #expect(abs((comparison?.segmentDeltas[2].timeDelta ?? 0) - 0.05) < 0.0001)

        let differentDistanceRun = SprintRecord(distance: 60, time: 7.50)
        #expect(SprintAnalytics.compare(primary: currentRun, against: differentDistanceRun) == nil)
    }

    @Test func parseSplitDistanceMarksAndDraftSplitExtractionWorkWithCommasAndSpaces() {
        let spaceSeparated = SprintAnalytics.parseSplitDistanceMarks(
            "12,5 25",
            expectedCount: 2,
            totalDistance: 40
        )
        #expect(spaceSeparated == [12.5, 25.0])

        let semicolonSeparated = SprintAnalytics.parseSplitDistanceMarks(
            "10; 30",
            expectedCount: 2,
            totalDistance: 60
        )
        #expect(semicolonSeparated == [10.0, 30.0])

        // Відмітка дорівнює загальній дистанції — некоректно
        #expect(
            SprintAnalytics.parseSplitDistanceMarks("10 30", expectedCount: 2, totalDistance: 30) == nil
        )
        // Невідповідна кількість
        #expect(
            SprintAnalytics.parseSplitDistanceMarks("10", expectedCount: 2, totalDistance: 30) == nil
        )

        let drafts = SprintDraftSplit.from(splits: [3.05, 1.80], splitDistances: [20, 10])
        #expect(drafts.map(\.cumulativeTime) == [1.80, 3.05])
        #expect(drafts.compactMap(\.distanceMark) == [10, 20])

        let extracted = SprintDraftSplit.extractArrays(from: drafts)
        #expect(extracted.splits == [1.80, 3.05])
        #expect(extracted.splitDistances == [10, 20])
    }

    @Test func sprintRecordLightweightMigrationPreservesLegacyRunsWithNilSplitDistances() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("SprintRecordMigration-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let storeURL = tempDir.appendingPathComponent("TrainingTracker.store")
        let sprintID = UUID()

        do {
            let legacySchema = Schema(versionedSchema: LegacySprintRecordSchema.self)
            let legacyConfig = ModelConfiguration(schema: legacySchema, url: storeURL)
            let legacyContainer = try ModelContainer(for: legacySchema, configurations: [legacyConfig])
            let legacyContext = legacyContainer.mainContext

            let legacySprint = LegacySprintRecordSchema.SprintRecord(
                id: sprintID,
                distance: 30,
                time: 4.12,
                splits: [1.78, 2.96],
                startType: .blocks,
                surface: .track,
                notes: "Старий запис без splitDistances"
            )
            legacyContext.insert(legacySprint)
            try legacyContext.save()
        }

        let currentSchema = Schema([
            WorkoutRecord.self,
            Exercise.self,
            JumpRecord.self,
            Template.self,
            SprintRecord.self,
            AthleteProfile.self,
            CustomExercise.self
        ])
        let currentConfig = ModelConfiguration(schema: currentSchema, url: storeURL)
        let migratedContainer = try ModelContainer(for: currentSchema, configurations: [currentConfig])
        let migratedSprints = try migratedContainer.mainContext.fetch(FetchDescriptor<SprintRecord>())

        #expect(migratedSprints.count == 1)
        let migrated = try #require(migratedSprints.first)
        #expect(migrated.id == sprintID)
        #expect(migrated.distance == 30)
        #expect(abs(migrated.time - 4.12) < 0.0001)
        #expect(migrated.splits == [1.78, 2.96])
        #expect(migrated.splitDistances == nil)

        // Автоматичний рівний поділ працює для мігрованого запису
        let segments = SprintAnalytics.buildSegments(for: migrated)
        #expect(segments.count == 3)
        #expect(segments[0].rangeTitle == "0–10 м")
    }
}

private enum LegacySprintRecordSchema: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }
    static var models: [any PersistentModel.Type] { [SprintRecord.self] }

    @Model
    final class SprintRecord {
        var id: UUID
        var date: Date
        var distance: Double
        var time: Double
        var splits: [Double]
        var startType: SprintStartType
        var surface: SprintSurface
        var notes: String?

        init(
            id: UUID = UUID(),
            date: Date = Date(),
            distance: Double,
            time: Double,
            splits: [Double] = [],
            startType: SprintStartType = .standing,
            surface: SprintSurface = .track,
            notes: String? = nil
        ) {
            self.id = id
            self.date = date
            self.distance = distance
            self.time = time
            self.splits = splits
            self.startType = startType
            self.surface = surface
            self.notes = notes
        }
    }
}
