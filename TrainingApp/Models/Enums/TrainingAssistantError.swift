import Foundation

enum TrainingAssistantError: LocalizedError, Equatable {
    case modelUnavailable
    case emptyResponse

    var errorDescription: String? {
        switch self {
        case .modelUnavailable:
            return "Локальна мовна модель недоступна на цьому пристрої."
        case .emptyResponse:
            return "Модель повернула порожню відповідь."
        }
    }
}
