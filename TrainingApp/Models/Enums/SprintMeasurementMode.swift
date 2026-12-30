import Foundation

enum SprintMeasurementMode: String, CaseIterable, Identifiable {
    case manual = "Ручний"
    case stopwatch = "Секундомір"
    case video = "Відео"

    var id: String { rawValue }
}
