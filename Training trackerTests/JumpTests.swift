import Foundation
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

    @Test func rsiComputesMetersPerContactSecondAndGuardsInvalidValues() {
        let validJump = JumpRecord(height: 45.0, type: .dropJump, contactTime: 0.20)
        #expect(validJump.rsi != nil)
        #expect(abs((validJump.rsi ?? 0) - 2.25) < 0.0001)

        let noContact = JumpRecord(height: 45.0, type: .dropJump, contactTime: nil)
        #expect(noContact.rsi == nil)

        let zeroContact = JumpRecord(height: 45.0, type: .dropJump, contactTime: 0)
        #expect(zeroContact.rsi == nil)
    }

    @Test func sayersPeakPowerUsesJumpTypeCoefficients() {
        let sj = JumpRecord(height: 40, type: .squatJump)
        // 51.9 * 40 + 48.9 * 75 - 2007 = 2076 + 3667.5 - 2007 = 3736.5
        #expect(abs((sj.peakPowerWatts(bodyWeightKg: 75) ?? 0) - 3736.5) < 0.01)

        let cmj = JumpRecord(height: 45, type: .contermovementJump)
        // 60.7 * 45 + 45.3 * 75 - 2055 = 2731.5 + 3397.5 - 2055 = 4074.0
        #expect(abs((cmj.peakPowerWatts(bodyWeightKg: 75) ?? 0) - 4074.0) < 0.01)

        #expect(cmj.peakPowerWatts(bodyWeightKg: 0) == nil)
        #expect(JumpRecord(height: 0, type: .contermovementJump).peakPowerWatts(bodyWeightKg: 75) == nil)
    }

    @Test func personalRecordsByTypePicksHighestJumpForEachType() {
        let records = [
            JumpRecord(height: 40, type: .squatJump),
            JumpRecord(height: 44.5, type: .squatJump),
            JumpRecord(height: 48, type: .contermovementJump),
            JumpRecord(height: 51, type: .contermovementJump),
            JumpRecord(height: 60, type: .boxJump)
        ]

        let prs = JumpAnalytics.personalRecordsByType(from: records)
        #expect(prs[.squatJump]?.height == 44.5)
        #expect(prs[.contermovementJump]?.height == 51)
        #expect(prs[.boxJump]?.height == 60)
        #expect(prs[.dropJump] == nil)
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
}
