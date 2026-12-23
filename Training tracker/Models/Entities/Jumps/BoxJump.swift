import Foundation

/// Стрибок з ящика / на тумбу (Box) — оцінюється за висотою стрибка без фази реактивного відскоку.
struct BoxJump: JumpProtocol {
    let id: String = JumpType.boxJump.rawValue
    let title: String = JumpType.boxJump.rawValue
    let shortName: String = "Box"
    let legacyJumpType: JumpType = .boxJump

    func peakPowerWatts(heightCm: Double, bodyWeightKg: Double) -> Double? {
        guard bodyWeightKg > 0, heightCm > 0 else { return nil }
        let power = 60.7 * heightCm + 45.3 * bodyWeightKg - 2055.0
        return max(0, power)
    }
}
