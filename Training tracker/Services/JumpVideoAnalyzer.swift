import AVFoundation
import CoreGraphics
import CoreTransferable
import Foundation
import Observation
import PhotosUI
import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct JumpVideoMovie: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let tempDir = FileManager.default.temporaryDirectory
            let ext = received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension
            let destination = tempDir.appendingPathComponent("jump-video-\(UUID().uuidString).\(ext)")
            if FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.removeItem(at: destination)
            }
            try FileManager.default.copyItem(at: received.file, to: destination)
            return Self(url: destination)
        }
    }
}

@MainActor
@Observable
final class JumpVideoAnalyzer {
    var currentFrameImage: UIImage?
    var currentTimeSeconds: Double = 0
    var durationSeconds: Double = 0
    var frameRate: Double = 60.0

    var takeoffTime: Double?
    var landingTime: Double?

    var isLoadingVideo: Bool = false
    var isLoadingFrame: Bool = false
    var errorMessage: String?

    @ObservationIgnored
    private var videoURL: URL?

    @ObservationIgnored
    private var imageGenerator: AVAssetImageGenerator?

    @ObservationIgnored
    private var frameTask: Task<Void, Never>?

    var hasVideo: Bool {
        imageGenerator != nil && durationSeconds > 0
    }

    var frameDuration: Double {
        1.0 / max(frameRate, 1.0)
    }

    var currentFrameIndex: Int {
        Int((currentTimeSeconds * frameRate).rounded())
    }

    var totalFramesEstimate: Int {
        max(1, Int((durationSeconds * frameRate).rounded()))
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
        frameTask?.cancel()
        cleanupTemporaryFile()

        isLoadingVideo = true
        errorMessage = nil
        currentFrameImage = nil
        takeoffTime = nil
        landingTime = nil
        currentTimeSeconds = 0
        durationSeconds = 0
        imageGenerator = nil

        defer {
            isLoadingVideo = false
        }

        do {
            guard let movie = try await item.loadTransferable(type: JumpVideoMovie.self) else {
                errorMessage = "Не вдалося завантажити вибране відео."
                return
            }

            videoURL = movie.url
            let asset = AVURLAsset(url: movie.url)

            let duration = try await asset.load(.duration)
            let seconds = CMTimeGetSeconds(duration)
            guard seconds.isFinite, seconds > 0 else {
                errorMessage = "Вибране відео порожнє або пошкоджене."
                return
            }

            let videoTracks = try await asset.loadTracks(withMediaType: .video)
            let nominalFPS: Float
            if let track = videoTracks.first {
                nominalFPS = try await track.load(.nominalFrameRate)
            } else {
                nominalFPS = 60.0
            }

            let generator = AVAssetImageGenerator(asset: asset)
            generator.appliesPreferredTrackTransform = true
            generator.requestedTimeToleranceBefore = .zero
            generator.requestedTimeToleranceAfter = .zero
            generator.maximumSize = CGSize(width: 960, height: 960)

            self.durationSeconds = seconds
            self.frameRate = nominalFPS > 0 ? Double(nominalFPS) : 60.0
            self.imageGenerator = generator
            self.currentTimeSeconds = 0

            await generateFrame(at: 0)
        } catch {
            errorMessage = "Помилка читання відео: \(error.localizedDescription)"
        }
    }

    func stepFrames(_ delta: Int) {
        guard hasVideo else { return }
        let target = currentTimeSeconds + (Double(delta) * frameDuration)
        seek(to: target)
    }

    func seek(to seconds: Double) {
        guard hasVideo else { return }
        let clamped = min(max(0, seconds), durationSeconds)
        currentTimeSeconds = clamped

        frameTask?.cancel()
        frameTask = Task { [weak self] in
            await self?.generateFrame(at: clamped)
        }
    }

    func markTakeoff() {
        takeoffTime = currentTimeSeconds
    }

    func markLanding() {
        landingTime = currentTimeSeconds
    }

    func resetMarkers() {
        takeoffTime = nil
        landingTime = nil
    }

    func resetAll() {
        frameTask?.cancel()
        cleanupTemporaryFile()
        imageGenerator = nil
        currentFrameImage = nil
        currentTimeSeconds = 0
        durationSeconds = 0
        frameRate = 60.0
        takeoffTime = nil
        landingTime = nil
        errorMessage = nil
    }

    private func generateFrame(at seconds: Double) async {
        guard let generator = imageGenerator else { return }
        isLoadingFrame = true
        defer { isLoadingFrame = false }

        let timescale = CMTimeScale(max(600, Int((frameRate * 10).rounded())))
        let requestedTime = CMTime(seconds: seconds, preferredTimescale: timescale)

        do {
            let result = try await generator.image(at: requestedTime)
            if Task.isCancelled { return }
            currentFrameImage = UIImage(cgImage: result.image)
        } catch is CancellationError {
            return
        } catch {
            if Task.isCancelled { return }
            errorMessage = "Не вдалося отримати кадр відео."
        }
    }

    private func cleanupTemporaryFile() {
        guard let url = videoURL else { return }
        try? FileManager.default.removeItem(at: url)
        videoURL = nil
    }
}
