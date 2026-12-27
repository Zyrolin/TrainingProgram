import Foundation

/// Вкладки кореневого `TabView`. Порядок `allCases` задає порядок вкладок у `MainTabView`.
enum AppTab: String, CaseIterable, Identifiable, Hashable {
    case status
    case workouts
    case jumps
    case sprints
    case progress

    var id: String { rawValue }

    /// Вкладка, яка відкривається при запуску додатку.
    nonisolated static let initial: AppTab = .status

    var title: String {
        switch self {
        case .status: "Стан"
        case .workouts: "Тренування"
        case .jumps: "Стрибки"
        case .sprints: "Спринти"
        case .progress: "Прогрес"
        }
    }

    var systemImage: String {
        switch self {
        case .status: "waveform.path.ecg"
        case .workouts: "dumbbell.fill"
        case .jumps: "figure.cross.training"
        case .sprints: "figure.run"
        case .progress: "chart.line.uptrend.xyaxis"
        }
    }
}
