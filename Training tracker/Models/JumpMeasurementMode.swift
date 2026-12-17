import Foundation

enum JumpMeasurementMode: String, CaseIterable, Identifiable {
    case manual = "Ручний"
    case flightTime = "Час польоту"
    case video = "Відео"

    var id: String { rawValue }
}
