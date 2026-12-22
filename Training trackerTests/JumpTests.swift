import Foundation
import SwiftData
import Testing
@testable import Training_tracker

@MainActor
struct JumpTests {

    @Test func heightFromFlightTimeComputesExpectedCentimeters() {
        // h = (9.81 * 0.5^2) / 8 * 100 = 30.65625 см
        let height = JumpRecord.heightFromFlightTime(0.5)
        #expect(abs(height - 30.65625) < 0.0001)

        #expect(JumpRecord.heightFromFlightTime(0) == 0)
        #expect(JumpRecord.heightFromFlightTime(-0.4) == 0)
    }

    @Test func jumpVideoAnalyzerUsesSharedScrubberToMeasureFlightTimeAndHeight() {
        let analyzer = JumpVideoAnalyzer()
        #expect(!analyzer.hasVideo)

        // 240 к/с таймлайн тривалістю 5 с
        analyzer.scrubber.configureTimelineForTesting(durationSeconds: 5.0, frameRate: 240.0)
        #expect(analyzer.hasVideo)
        #expect(analyzer.totalFramesEstimate == 1200)

        analyzer.seek(to: 1.000)
        analyzer.markTakeoff()
        // 120 кадрів на 240 к/с = рівно 0.500 с польоту
        analyzer.stepFrames(120)
        analyzer.markLanding()

        #expect(abs((analyzer.flightTime ?? 0) - 0.500) < 0.0001)
        #expect(abs((analyzer.calculatedHeightCm ?? 0) - 30.65625) < 0.0001)

        // Приземлення раніше за відрив -> nil
        analyzer.seek(to: 0.800)
        analyzer.markLanding()
        #expect(analyzer.flightTime == nil)
        #expect(analyzer.calculatedHeightCm == nil)

        analyzer.resetMarkers()
        #expect(analyzer.takeoffTime == nil)
        #expect(analyzer.landingTime == nil)
        #expect(analyzer.hasVideo)

        analyzer.resetAll()
        #expect(!analyzer.hasVideo)
    }

    @Test func rsiComputesOnlyForRSIMeasurableGroundContactJumpsAndGuardsInvalidValues() {
        let validDropJump = JumpRecord(height: 45.0, jump: DropJump(), contactTime: 0.20)
        #expect(validDropJump.rsi != nil)
        #expect(abs((validDropJump.rsi ?? 0) - 2.25) < 0.0001)

        let noContact = JumpRecord(height: 45.0, jump: DropJump(), contactTime: nil)
        #expect(noContact.rsi == nil)

        let zeroContact = JumpRecord(height: 45.0, jump: DropJump(), contactTime: 0)
        #expect(zeroContact.rsi == nil)

        // Звичайні стрибки без попереднього приземлення не підписані під RSIMeasurableJump -> rsi завжди nil
        let cmjWithStrayContact = JumpRecord(height: 45.0, type: .contermovementJump, contactTime: 0.20)
        #expect(cmjWithStrayContact.rsi == nil)

        let convenienceCMJ = JumpRecord(height: 45.0, jump: CountermovementJump(), contactTime: 0.20)
        #expect(convenienceCMJ.contactTime == nil)
        #expect(convenienceCMJ.rsi == nil)
    }

    @Test func jumpInterfacesIncludeHeightPowerAndOptionalRSIForGroundContactJumps() {
        let sj: any JumpProtocol = SquatJump()
        let cmj: any JumpProtocol = CountermovementJump()
        let box: any JumpProtocol = BoxJump()
        let dj: any JumpProtocol = DropJump()

        #expect(!JumpRegistry.isGroundContactJump(sj))
        #expect(!JumpRegistry.isGroundContactJump(cmj))
        #expect(!JumpRegistry.isGroundContactJump(box))
        #expect(JumpRegistry.isGroundContactJump(dj))

        #expect(JumpRegistry.rsiJump(from: sj) == nil)
        #expect(JumpRegistry.rsiJump(from: cmj) == nil)
        #expect(JumpRegistry.rsiJump(from: box) == nil)
        #expect(JumpRegistry.rsiJump(from: dj) != nil)

        // Для DJ доступні і висота (см), і потужність (Вт), і RSI
        let djRecord = JumpRecord(height: 45.0, jump: dj, contactTime: 0.20)
        let djWithoutContact = JumpRecord(height: 45.0, type: .dropJump, contactTime: nil)
        let cmjRecord = JumpRecord(height: 48.4, jump: cmj)

        #expect(dj.formattedHeight(for: djRecord) == "45.0 см")
        #expect(djRecord.formattedPrimaryResult == "45.0 см • RSI 2.25")
        #expect(djWithoutContact.formattedPrimaryResult == "45.0 см")
        #expect(djRecord.peakPowerWatts(bodyWeightKg: 75) != nil)
        #expect(cmjRecord.formattedPrimaryResult == "48.4 см")

        // Зміна виду стрибка з DJ на CMJ очищує contactTime
        djRecord.applyJumpDefinition(cmj)
        #expect(djRecord.contactTime == nil)
        #expect(djRecord.formattedPrimaryResult == "45.0 см")
    }

    @Test func chartMetricsKeepHeightAndPowerAndAddRSITabForRSIMeasurableJumps() {
        let dj = DropJump()
        let cmj = CountermovementJump()
        let sj = SquatJump()
        let box = BoxJump()

        // Для DJ є і Висота (см), і Потужність (Вт), і додаткова вкладка RSI
        #expect(JumpChartMetric.availableMetrics(for: dj) == [.height, .peakPower, .rsi])
        #expect(JumpChartMetric.normalizedMetric(.height, for: dj) == .height)
        #expect(JumpChartMetric.normalizedMetric(.peakPower, for: dj) == .peakPower)
        #expect(JumpChartMetric.normalizedMetric(.rsi, for: dj) == .rsi)

        // Для стрибків без розрахунку RSI — тільки Висота (см) і Потужність (Вт)
        for nonContactJump: any JumpProtocol in [sj, cmj, box] {
            #expect(JumpChartMetric.availableMetrics(for: nonContactJump) == [.height, .peakPower])
            #expect(JumpChartMetric.normalizedMetric(.rsi, for: nonContactJump) == .height)
            #expect(JumpChartMetric.normalizedMetric(.peakPower, for: nonContactJump) == .peakPower)
        }

        #expect(JumpChartMetric.allCases.count == 3)
    }

    @Test func sayersPeakPowerUsesPolymorphicJumpProtocolCoefficients() {
        let sj = JumpRecord(height: 40, jump: SquatJump())
        // 51.9 * 40 + 48.9 * 75 - 2007 = 2076 + 3667.5 - 2007 = 3736.5
        #expect(abs((sj.peakPowerWatts(bodyWeightKg: 75) ?? 0) - 3736.5) < 0.01)

        let cmj = JumpRecord(height: 45, jump: CountermovementJump())
        // 60.7 * 45 + 45.3 * 75 - 2055 = 2731.5 + 3397.5 - 2055 = 4074.0
        #expect(abs((cmj.peakPowerWatts(bodyWeightKg: 75) ?? 0) - 4074.0) < 0.01)

        let dj = JumpRecord(height: 45, jump: DropJump(), contactTime: 0.18)
        #expect(abs((dj.peakPowerWatts(bodyWeightKg: 75) ?? 0) - 4074.0) < 0.01)

        #expect(cmj.peakPowerWatts(bodyWeightKg: 0) == nil)
        #expect(JumpRecord(height: 0, jump: CountermovementJump()).peakPowerWatts(bodyWeightKg: 75) == nil)
    }

    @Test func personalRecordsPickHighestHeightForStandardJumpsAndHighestRSIWithHeightFallbackForGroundContactJumps() {
        let lowerHeightBetterRSI = JumpRecord(height: 40, jump: DropJump(), contactTime: 0.16) // RSI = 2.50
        let higherHeightLowerRSI = JumpRecord(height: 44, jump: DropJump(), contactTime: 0.25) // RSI = 1.76

        let records = [
            JumpRecord(height: 40, jump: SquatJump()),
            JumpRecord(height: 44.5, jump: SquatJump()),
            JumpRecord(height: 48, jump: CountermovementJump()),
            JumpRecord(height: 51, jump: CountermovementJump()),
            JumpRecord(height: 60, jump: BoxJump()),
            higherHeightLowerRSI,
            lowerHeightBetterRSI
        ]

        let prs = JumpAnalytics.personalRecordsByType(from: records)
        #expect(prs[.squatJump]?.height == 44.5)
        #expect(prs[.contermovementJump]?.height == 51)
        #expect(prs[.boxJump]?.height == 60)
        #expect(prs[.dropJump]?.id == lowerHeightBetterRSI.id)
        #expect(abs((prs[.dropJump]?.rsi ?? 0) - 2.50) < 0.0001)

        // Якщо DJ збережено без часу контакту, PR все одно визначається за висотою
        let djWithoutContact1 = JumpRecord(height: 41, jump: DropJump(), contactTime: nil)
        let djWithoutContact2 = JumpRecord(height: 46, jump: DropJump(), contactTime: nil)
        let fallbackPRs = JumpAnalytics.personalRecordsByType(from: [djWithoutContact1, djWithoutContact2])
        #expect(fallbackPRs[.dropJump]?.id == djWithoutContact2.id)
    }

    @Test func customJumpTypesCanBeAddedViaProtocolsWithoutChangingAnalyticsOrChartLogic() {
        let pogo = PogoTestJump()
        let singleLeg = SingleLegTestJump()
        let extendedRegistry: [any JumpProtocol] = JumpRegistry.allJumps + [pogo, singleLeg]

        let pogo1 = JumpRecord(height: 30, jump: pogo, contactTime: 0.15) // RSI 2.00
        let pogo2 = JumpRecord(height: 33, jump: pogo, contactTime: 0.15) // RSI 2.20
        let sl1 = JumpRecord(height: 28, jump: singleLeg)
        let sl2 = JumpRecord(height: 31.5, jump: singleLeg)

        #expect(JumpChartMetric.availableMetrics(for: pogo) == [.height, .peakPower, .rsi])
        #expect(JumpChartMetric.availableMetrics(for: singleLeg) == [.height, .peakPower])
        #expect(pogo.formattedPrimaryMetric(for: pogo2) == "33.0 см • RSI 2.20")
        #expect(singleLeg.formattedPrimaryMetric(for: sl2) == "31.5 см")

        let prs = JumpAnalytics.personalRecordsByJumpID(
            from: [pogo1, pogo2, sl1, sl2],
            registeredJumps: extendedRegistry
        )
        #expect(prs[pogo.id]?.id == pogo2.id)
        #expect(prs[singleLeg.id]?.id == sl2.id)
    }

    @Test func cnsReadinessRequiresAtLeastTwoCMJRecords() {
        let singleCMJ = [
            JumpRecord(height: 50, type: .contermovementJump),
            JumpRecord(height: 48, type: .squatJump)
        ]
        #expect(JumpAnalytics.cnsReadiness(from: singleCMJ) == nil)
    }

    @Test func cnsReadinessClassifiesDeviationLevelsCorrectly() {
        let now = Date()
        let day: TimeInterval = 86_400

        // Базове середнє = 50.0 см
        let baseline1 = JumpRecord(date: now.addingTimeInterval(-10 * day), height: 49, type: .contermovementJump)
        let baseline2 = JumpRecord(date: now.addingTimeInterval(-5 * day), height: 51, type: .contermovementJump)

        let optimalLatest = JumpRecord(date: now, height: 52, type: .contermovementJump) // +4%
        let optimalSummary = JumpAnalytics.cnsReadiness(from: [baseline1, baseline2, optimalLatest])
        #expect(optimalSummary?.level == .optimal)
        #expect(abs((optimalSummary?.percentDeviation ?? 0) - 4.0) < 0.01)

        let normalLatest = JumpRecord(date: now, height: 49.5, type: .contermovementJump) // -1%
        let normalSummary = JumpAnalytics.cnsReadiness(from: [baseline1, baseline2, normalLatest])
        #expect(normalSummary?.level == .normal)

        let mildLatest = JumpRecord(date: now, height: 47.5, type: .contermovementJump) // -5%
        let mildSummary = JumpAnalytics.cnsReadiness(from: [baseline1, baseline2, mildLatest])
        #expect(mildSummary?.level == .mildFatigue)

        let highLatest = JumpRecord(date: now, height: 45.0, type: .contermovementJump) // -10%
        let highSummary = JumpAnalytics.cnsReadiness(from: [baseline1, baseline2, highLatest])
        #expect(highSummary?.level == .highFatigue)
    }

    @Test func eccentricUtilizationRatioClassifiesAllLevelsAndFiltersByStartDate() {
        let now = Date()
        let day: TimeInterval = 86_400

        // Без SJ або без CMJ -> nil
        #expect(JumpAnalytics.eccentricUtilizationRatio(from: [JumpRecord(height: 50, type: .contermovementJump)]) == nil)
        #expect(JumpAnalytics.eccentricUtilizationRatio(from: [JumpRecord(height: 45, type: .squatJump)]) == nil)

        // < 1.05 -> .speedDeficit (41 / 40 = 1.025)
        let speedDeficitSummary = JumpAnalytics.eccentricUtilizationRatio(
            from: [
                JumpRecord(height: 40, type: .squatJump),
                JumpRecord(height: 41, type: .contermovementJump)
            ]
        )
        #expect(speedDeficitSummary?.level == .speedDeficit)
        #expect(abs((speedDeficitSummary?.ratio ?? 0) - 1.025) < 0.0001)
        #expect(abs((speedDeficitSummary?.percentGain ?? 0) - 2.5) < 0.01)

        // 1.05...1.15 -> .balanced (44 / 40 = 1.10)
        let balancedSummary = JumpAnalytics.eccentricUtilizationRatio(
            from: [
                JumpRecord(height: 40, type: .squatJump),
                JumpRecord(height: 44, type: .contermovementJump)
            ]
        )
        #expect(balancedSummary?.level == .balanced)
        #expect(abs((balancedSummary?.ratio ?? 0) - 1.10) < 0.0001)

        // > 1.15 -> .strengthDeficit (48 / 40 = 1.20), також перевірка startDate
        let oldHigherSJ = JumpRecord(date: now.addingTimeInterval(-45 * day), height: 46, type: .squatJump)
        let recentSJ = JumpRecord(date: now.addingTimeInterval(-3 * day), height: 40, type: .squatJump)
        let recentCMJ = JumpRecord(date: now.addingTimeInterval(-2 * day), height: 48, type: .contermovementJump)

        let recentWindowStart = now.addingTimeInterval(-7 * day)
        let filteredEUR = JumpAnalytics.eccentricUtilizationRatio(
            from: [oldHigherSJ, recentSJ, recentCMJ],
            startDate: recentWindowStart
        )
        #expect(filteredEUR?.bestSJ == 40)
        #expect(filteredEUR?.bestCMJ == 48)
        #expect(filteredEUR?.level == .strengthDeficit)
        #expect(abs((filteredEUR?.ratio ?? 0) - 1.20) < 0.0001)
    }

    @Test func jumpRecordLightweightMigrationPreservesLegacyRecordsAndResolvesJumpDefinitions() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("JumpRecordMigration-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let storeURL = tempDir.appendingPathComponent("TrainingTracker.store")
        let legacyCMJID = UUID()
        let legacyDJID = UUID()

        do {
            let legacySchema = Schema(versionedSchema: LegacyJumpRecordSchema.self)
            let legacyConfig = ModelConfiguration(schema: legacySchema, url: storeURL)
            let legacyContainer = try ModelContainer(for: legacySchema, configurations: [legacyConfig])
            let legacyContext = legacyContainer.mainContext

            legacyContext.insert(
                LegacyJumpRecordSchema.JumpRecord(
                    id: legacyCMJID,
                    height: 50.5,
                    type: .contermovementJump
                )
            )
            legacyContext.insert(
                LegacyJumpRecordSchema.JumpRecord(
                    id: legacyDJID,
                    height: 42.0,
                    type: .dropJump,
                    contactTime: 0.21
                )
            )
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
        let migratedJumps = try migratedContainer.mainContext.fetch(FetchDescriptor<JumpRecord>())

        #expect(migratedJumps.count == 2)

        let migratedCMJ = try #require(migratedJumps.first(where: { $0.id == legacyCMJID }))
        #expect(migratedCMJ.typeIdentifier == nil)
        #expect(migratedCMJ.jumpDefinition.shortName == "CMJ")
        #expect(!(migratedCMJ.jumpDefinition is any GroundContactJump))
        #expect(migratedCMJ.formattedPrimaryResult == "50.5 см")

        let migratedDJ = try #require(migratedJumps.first(where: { $0.id == legacyDJID }))
        #expect(migratedDJ.jumpDefinition is any RSIMeasurableJump)
        #expect(migratedDJ.formattedPrimaryResult == "42.0 см • RSI 2.00")
    }
}

@MainActor
private struct PogoTestJump: RSIMeasurableJump {
    let id: String = "custom.pogo_jump"
    let title: String = "Серійні стрибки Pogo"
    let shortName: String = "Pogo"
    let legacyJumpType: JumpType = .dropJump

    func peakPowerWatts(heightCm: Double, bodyWeightKg: Double) -> Double? {
        guard bodyWeightKg > 0, heightCm > 0 else { return nil }
        return max(0, 60.7 * heightCm + 45.3 * bodyWeightKg - 2055.0)
    }
}

@MainActor
private struct SingleLegTestJump: JumpProtocol {
    let id: String = "custom.single_leg_cmj"
    let title: String = "Стрибок на одній нозі"
    let shortName: String = "1L-CMJ"
    let legacyJumpType: JumpType = .contermovementJump

    func peakPowerWatts(heightCm: Double, bodyWeightKg: Double) -> Double? {
        guard bodyWeightKg > 0, heightCm > 0 else { return nil }
        return max(0, 60.7 * heightCm + 45.3 * bodyWeightKg - 2055.0)
    }
}

private enum LegacyJumpRecordSchema: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }
    static var models: [any PersistentModel.Type] { [JumpRecord.self] }

    @Model
    final class JumpRecord {
        var id: UUID
        var date: Date
        var height: Double
        var type: JumpType
        var flightTime: Double?
        var contactTime: Double?
        var notes: String?

        init(
            date: Date = Date(),
            id: UUID = UUID(),
            height: Double,
            type: JumpType,
            flightTime: Double? = nil,
            contactTime: Double? = nil,
            notes: String? = nil
        ) {
            self.date = date
            self.id = id
            self.height = height
            self.type = type
            self.flightTime = flightTime
            self.contactTime = contactTime
            self.notes = notes
        }
    }
}
