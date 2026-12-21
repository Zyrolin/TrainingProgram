import Foundation

/// Єдиний реєстр і фабрика усіх видів стрибків у застосунку.
/// Для додавання нового виду стрибка достатньо створити нову структуру в `Models/Jumps/`,
/// підписати її під `JumpProtocol` (та за потреби `GroundContactJump` / `RSIMeasurableJump`)
/// і додати екземпляр до `allJumps`.
struct JumpRegistry {
    private init() {}

    static let defaultJump: any JumpProtocol = CountermovementJump()

    static let allJumps: [any JumpProtocol] = [
        SquatJump(),
        CountermovementJump(),
        BoxJump(),
        DropJump()
    ]

    static func jump(
        forID id: String,
        in jumps: [any JumpProtocol] = allJumps
    ) -> any JumpProtocol {
        if let match = jumps.first(where: { $0.id == id }) {
            return match
        }
        return jumps.first ?? defaultJump
    }

    static func jump(
        for type: JumpType,
        in jumps: [any JumpProtocol] = allJumps
    ) -> any JumpProtocol {
        if let match = jumps.first(where: { $0.id == type.rawValue || $0.legacyJumpType == type }) {
            return match
        }
        return defaultJump
    }

    static func jump(
        for record: JumpRecord,
        in jumps: [any JumpProtocol] = allJumps
    ) -> any JumpProtocol {
        if let explicitID = record.typeIdentifier,
           !explicitID.isEmpty,
           let match = jumps.first(where: { $0.id == explicitID }) {
            return match
        }
        return jump(for: record.type, in: jumps)
    }

    /// Поліморфна перевірка, чи відбувається стрибок із фазою приземлення або затримкою на землі.
    static func isGroundContactJump(_ jump: any JumpProtocol) -> Bool {
        jump is any GroundContactJump
    }

    /// Повертає інтерфейс розрахунку RSI, якщо стрибок підтримує RSI (виконується з контактом із землею).
    static func rsiJump(from jump: any JumpProtocol) -> (any RSIMeasurableJump)? {
        jump as? any RSIMeasurableJump
    }
}
