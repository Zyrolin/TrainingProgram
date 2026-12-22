import Foundation
import Observation
import PhotosUI
import SwiftUI
import UIKit

@MainActor
@Observable
final class JumpVideoAnalyzer {
    let scrubber = VideoFrameScrubber()

    var takeoffTime: Double?
    var landingTime: Double?

    var currentFrameImage: UIImage? {
        scrubber.currentFrameImage
    }

    var currentTimeSeconds: Double {
        scrubber.currentTimeSeconds
    }

    var durationSeconds: Double {
        scrubber.durationSeconds
    }

    var frameRate: Double {
        scrubber.frameRate
    }

    var isLoadingVideo: Bool {
        scrubber.isLoadingVideo
    }

    var isLoadingFrame: Bool {
        scrubber.isLoadingFrame
    }

    var errorMessage: String? {
        scrubber.errorMessage
    }

    var hasVideo: Bool {
        scrubber.hasVideo
    }

    var frameDuration: Double {
        scrubber.frameDuration
    }

    var currentFrameIndex: Int {
        scrubber.currentFrameIndex
    }

    var totalFramesEstimate: Int {
        scrubber.totalFramesEstimate
    }

    var flightTime: Double? {
        guard let takeoff = takeoffTime, let landing = landingTime, landing > takeoff else {
            return nil
        }
        return landing - takeoff
    }

    var calculatedHeightCm: Double? {
        guard let flightTime else { return nil }
        return JumpRecord.heightFromFlightTime(flightTime)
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

    func markTakeoff() {
        takeoffTime = scrubber.currentTimeSeconds
    }

    func markLanding() {
        landingTime = scrubber.currentTimeSeconds
    }

    func resetMarkers() {
        takeoffTime = nil
        landingTime = nil
    }

    func resetAll() {
        resetMarkers()
        scrubber.resetAll()
    }
}
