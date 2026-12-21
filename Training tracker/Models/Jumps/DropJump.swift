import Foundation

/// Стрибок у глибину (DJ) — виконується з приземленням та мінімальною затримкою (контактом) на землі,
/// тому реалізує `GroundContactJump` та `RSIMeasurableJump`, а на екран виводиться RSI замість висоти.
struct DropJump: RSIMeasurableJump {
    let id: String = JumpType.dropJump.rawValue
    let title: String = JumpType.dropJump.rawValue
    let shortName: String = "DJ"
    let legacyJumpType: JumpType = .dropJump

    func peakPowerWatts(heightCm: Double, bodyWeightKg: Double) -> Double? {
        guard bodyWeightKg > 0, heightCm > 0 else { return nil }
        let power = 60.7 * heightCm + 45.3 * bodyWeightKg - 2055.0
        return max(0, power)
    }
}
