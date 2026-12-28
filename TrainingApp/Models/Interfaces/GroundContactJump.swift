import Foundation

/// Інтерфейс стрибка, який відбувається з фазою приземлення або затримкою (контактом) на землі
/// перед відштовхуванням.
protocol GroundContactJump: JumpProtocol {
    /// Підказка поля введення часу контакту з опорою українською мовою.
    var contactTimePlaceholder: String { get }

    /// Перевіряє, чи є введений час контакту з опорою (с) коректним додатним числом.
    func isValidContactTime(_ contactTime: Double?) -> Bool
}

extension GroundContactJump {
    var contactTimePlaceholder: String {
        "Час контакту із землею (с, напр. 0.20)"
    }

    func isValidContactTime(_ contactTime: Double?) -> Bool {
        guard let contactTime else { return false }
        return contactTime > 0
    }
}
