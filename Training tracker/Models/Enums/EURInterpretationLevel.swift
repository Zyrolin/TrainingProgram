import Foundation
import SwiftUI

enum EURInterpretationLevel: Equatable {
    case speedDeficit
    case balanced
    case strengthDeficit

    var title: String {
        switch self {
        case .speedDeficit:
            return "Дефіцит реактивності (< 1.05)"
        case .balanced:
            return "Оптимальний баланс (1.05–1.15)"
        case .strengthDeficit:
            return "Акцент на максимальну силу (> 1.15)"
        }
    }

    var recommendation: String {
        switch self {
        case .speedDeficit:
            return "Контр-рух дає малий приріст над SJ. Додайте пліометрику та швидкісно-силову роботу."
        case .balanced:
            return "Збалансована реалізація пружної енергії та силового потенціалу."
        case .strengthDeficit:
            return "Пружні властивості реалізуються добре — ріст базової сили підніме обидва показники."
        }
    }

    var color: Color {
        switch self {
        case .speedDeficit:
            return .orange
        case .balanced:
            return .green
        case .strengthDeficit:
            return .blue
        }
    }
}
