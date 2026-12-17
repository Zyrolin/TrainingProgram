import Foundation

enum SprintAudioPhase: Equatable {
    case idle
    case onYourMarks
    case set
    case waitingForSignal

    var statusText: String {
        switch self {
        case .idle:
            ""
        case .onYourMarks:
            "На старт..."
        case .set:
            "Увага..."
        case .waitingForSignal:
            "Очікуйте сигнал..."
        }
    }
}
