import Foundation

/// Категорії історії записів на вкладці «Прогрес».
enum HistoryCategory: String, CaseIterable, Identifiable {
    case workouts = "Тренування"
    case jumps = "Стрибки"
    case sprints = "Спринти"

    var id: String { rawValue }
}
