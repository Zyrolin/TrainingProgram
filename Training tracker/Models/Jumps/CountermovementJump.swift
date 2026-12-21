import Foundation

/// Стрибок з контр-рухом (CMJ) — базовий вертикальний стрибок для оцінки вибухової сили та готовності ЦНС.
struct CountermovementJump: JumpProtocol {
    let id: String = JumpType.contermovementJump.rawValue
    let title: String = JumpType.contermovementJump.rawValue
    let shortName: String = "CMJ"
    let legacyJumpType: JumpType = .contermovementJump
    let isCountermovementJump: Bool = true

    func peakPowerWatts(heightCm: Double, bodyWeightKg: Double) -> Double? {
        guard bodyWeightKg > 0, heightCm > 0 else { return nil }
        let power = 60.7 * heightCm + 45.3 * bodyWeightKg - 2055.0
        return max(0, power)
    }
}
