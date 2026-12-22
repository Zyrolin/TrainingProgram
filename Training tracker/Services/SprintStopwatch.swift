import Foundation
import Observation

@MainActor
@Observable
final class SprintStopwatch {
    typealias State = SprintStopwatchState

    private(set) var state: SprintStopwatchState = .idle
    private(set) var startTimestamp: CFAbsoluteTime?
    private(set) var finalElapsed: TimeInterval = 0
    private(set) var splits: [Double] = []

    var isRunning: Bool {
        state == .running
    }

    func start(at timestamp: CFAbsoluteTime = CFAbsoluteTimeGetCurrent()) {
        startTimestamp = timestamp
        finalElapsed = 0
        splits = []
        state = .running
    }

    func recordSplit(at timestamp: CFAbsoluteTime = CFAbsoluteTimeGetCurrent()) {
        guard state == .running, let startTimestamp else { return }
        let splitTime = max(0, timestamp - startTimestamp)
        splits.append(splitTime)
    }

    func stop(at timestamp: CFAbsoluteTime = CFAbsoluteTimeGetCurrent()) {
        guard state == .running, let startTimestamp else { return }
        finalElapsed = max(0, timestamp - startTimestamp)
        state = .finished
    }

    /// Зупиняє активний замір інтервалу (наприклад, час польоту стрибка «Відрив → Приземлення»),
    /// повертає виміряний час не менший за `minimumInterval` та одразу скидає таймер у `.idle`.
    @discardableResult
    func stopAndReset(
        minimumInterval: TimeInterval = 0,
        at timestamp: CFAbsoluteTime = CFAbsoluteTimeGetCurrent()
    ) -> TimeInterval? {
        guard state == .running else { return nil }
        stop(at: timestamp)
        let measured = max(minimumInterval, finalElapsed)
        reset()
        return measured
    }

    func reset() {
        startTimestamp = nil
        finalElapsed = 0
        splits = []
        state = .idle
    }

    func elapsedTime(at timestamp: CFAbsoluteTime = CFAbsoluteTimeGetCurrent()) -> TimeInterval {
        switch state {
        case .idle:
            return 0
        case .running:
            guard let startTimestamp else { return 0 }
            return max(0, timestamp - startTimestamp)
        case .finished:
            return finalElapsed
        }
    }

    /// Форматування часу у вигляді `00.00` (або `m:ss.cc` для триваліших забігів)
    static func formatTime(_ seconds: Double) -> String {
        let clamped = max(0, seconds)
        if clamped >= 60 {
            let minutes = Int(clamped) / 60
            let remainder = clamped - Double(minutes * 60)
            return String(format: "%d:%05.2f", minutes, remainder)
        }
        return String(format: "%05.2f", clamped)
    }

    /// Високоточне форматування коротких інтервалів у секундах із тисячними (`0.540`) — для часу польоту та кадрів відео.
    static func formatPreciseSeconds(_ seconds: Double) -> String {
        String(format: "%.3f", max(0, seconds))
    }

    /// Парсинг числа з урахуванням крапки та коми (актуально для української розкладки)
    static func parseDecimal(_ text: String) -> Double? {
        let normalized = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        return Double(normalized)
    }
}
