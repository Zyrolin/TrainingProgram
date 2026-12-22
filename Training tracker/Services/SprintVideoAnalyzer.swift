import Foundation
import Observation
import PhotosUI
import SwiftUI

@MainActor
@Observable
final class SprintVideoAnalyzer {
    let scrubber = VideoFrameScrubber()

    var startTime: Double?
    var finishTime: Double?
    private(set) var splitTimestamps: [Double] = []

    var hasVideo: Bool {
        scrubber.hasVideo
    }

    var currentTimeSeconds: Double {
        scrubber.currentTimeSeconds
    }

    /// Повідомлення про некоректний порядок часових маркерів на відео або `nil`, якщо маркери валідні.
    var validationErrorMessage: String? {
        if let start = startTime, let finish = finishTime, finish <= start {
            return "Момент фінішу має бути пізніше за момент старту."
        }
        if let start = startTime, splitTimestamps.contains(where: { $0 <= start }) {
            return "Усі проміжні спліти мають бути пізніше за момент старту."
        }
        if let finish = finishTime, splitTimestamps.contains(where: { $0 >= finish }) {
            return "Усі проміжні спліти мають бути раніше за момент фінішу."
        }
        return nil
    }

    /// Загальний час забігу (с) між кадром старту та кадром фінішу, якщо маркери валідні.
    var totalElapsedTime: Double? {
        guard validationErrorMessage == nil,
              let start = startTime,
              let finish = finishTime,
              finish > start else {
            return nil
        }
        return finish - start
    }

    /// Накопичені часи проміжних сплітів відносно моменту старту (у секундах, відсортовані за зростанням).
    var relativeSplits: [Double] {
        guard let start = startTime else { return [] }
        return splitTimestamps
            .filter { timestamp in
                guard timestamp > start else { return false }
                if let finish = finishTime {
                    return timestamp < finish
                }
                return true
            }
            .sorted()
            .map { $0 - start }
    }

    func loadVideo(from item: PhotosPickerItem) async {
        await scrubber.loadVideo(from: item) { [weak self] in
            self?.resetMarkers()
        }
    }

    func stepFrames(_ delta: Int) {
        scrubber.stepFrames(delta)
    }

    func seek(to seconds: Double) {
        scrubber.seek(to: seconds)
    }

    func markStart() {
        startTime = scrubber.currentTimeSeconds
    }

    func markFinish() {
        finishTime = scrubber.currentTimeSeconds
    }

    /// Додає проміжний спліт на поточному кадрі відео (ігнорує дублікат на тому ж самому кадрі).
    @discardableResult
    func addSplitAtCurrentFrame() -> Bool {
        guard scrubber.hasVideo else { return false }
        let timestamp = scrubber.currentTimeSeconds
        let tolerance = max(0.0005, scrubber.frameDuration * 0.25)
        if splitTimestamps.contains(where: { abs($0 - timestamp) < tolerance }) {
            return false
        }
        splitTimestamps.append(timestamp)
        splitTimestamps.sort()
        return true
    }

    func removeSplit(at index: Int) {
        guard splitTimestamps.indices.contains(index) else { return }
        splitTimestamps.remove(at: index)
    }

    func clearSplits() {
        splitTimestamps.removeAll()
    }

    func resetMarkers() {
        startTime = nil
        finishTime = nil
        splitTimestamps.removeAll()
    }

    func resetAll() {
        resetMarkers()
        scrubber.resetAll()
    }
}
