import Foundation

/// Стрибок із підсіду (SJ) — виконується без попереднього контр-руху та без фази приземлення перед відштовхуванням.
struct SquatJump: JumpProtocol {
    let id: String = JumpType.squatJump.rawValue
    let title: String = JumpType.squatJump.rawValue
    let shortName: String = "SJ"
    let legacyJumpType: JumpType = .squatJump
    let isSquatJump: Bool = true

    func peakPowerWatts(heightCm: Double, bodyWeightKg: Double) -> Double? {
        guard bodyWeightKg > 0, heightCm > 0 else { return nil }
        let power = 51.9 * heightCm + 48.9 * bodyWeightKg - 2007.0
        return max(0, power)
    }
}
