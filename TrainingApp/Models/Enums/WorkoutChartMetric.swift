import Foundation

enum WorkoutChartMetric: String, CaseIterable, Identifiable {
    case volume = "Об'єм (кг)"
    case exerciseWeight = "Прогрес у вправі"

    var id: String { rawValue }
}
