import Foundation

enum WorkoutChartMetric: String, CaseIterable, Identifiable {
    case volume = "Об'єм (кг)"
    case exerciseWeight = "Вага у вправі (кг)"

    var id: String { rawValue }
}
