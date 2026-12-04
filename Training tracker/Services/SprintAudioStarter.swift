import AudioToolbox
import AVFoundation
import Foundation
import Observation
import UIKit

@MainActor
@Observable
final class SprintAudioStarter: NSObject, AVSpeechSynthesizerDelegate {
    enum Phase: Equatable {
        case idle
        case onYourMarks
        case set
        case waitingForSignal

        var statusText: String {
            switch self {
            case .idle:
                ""
            case .onYourMarks:
                "На старт..."
            case .set:
                "Увага..."
            case .waitingForSignal:
                "Очікуйте сигнал..."
            }
        }
    }

    private(set) var phase: Phase = .idle

    var isRunning: Bool {
        phase != .idle
    }

    private let synthesizer = AVSpeechSynthesizer()
    private var audioEngine: AVAudioEngine?
    private var playerNode: AVAudioPlayerNode?
    private var sequenceTask: Task<Void, Never>?
    private var speechContinuation: CheckedContinuation<Void, Never>?

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func startSequence(onStartSignal: @escaping @MainActor () -> Void) {
        cancel()

        configureAudioSession()
        prepareToneEngine()

        sequenceTask = Task { [weak self] in
            guard let self else { return }
            defer {
                if !Task.isCancelled {
                    self.phase = .idle
                }
            }

            // 1. «На старт»
            self.phase = .onYourMarks
            await self.speakAndWait("На старт", maxWaitSeconds: 2.5)
            if Task.isCancelled { return }

            try? await Task.sleep(for: .seconds(1.1))
            if Task.isCancelled { return }

            // 2. «Увага»
            self.phase = .set
            await self.speakAndWait("Увага", maxWaitSeconds: 2.0)
            if Task.isCancelled { return }

            // 3. Випадкова затримка 1.2 – 2.5 секунди
            self.phase = .waitingForSignal
            let randomDelay = Double.random(in: 1.2...2.5)
            try? await Task.sleep(for: .seconds(randomDelay))
            if Task.isCancelled { return }

            // 4. Стартовий сигнал + негайний запуск секундоміра
            self.playStartSignal()
            onStartSignal()
            self.phase = .idle
        }
    }

    func cancel() {
        sequenceTask?.cancel()
        sequenceTask = nil

        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        resumeSpeechContinuationIfNeeded()
        phase = .idle
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default, options: [.duckOthers])
            try session.setActive(true)
        } catch {
            // Ігноруємо помилку аудіосесії на симуляторі або при обмеженнях пристрою
        }
    }

    private func prepareToneEngine() {
        if audioEngine != nil { return }
        let engine = AVAudioEngine()
        let player = AVAudioPlayerNode()
        engine.attach(player)

        let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)
        engine.connect(player, to: engine.mainMixerNode, format: format)

        do {
            try engine.start()
            self.audioEngine = engine
            self.playerNode = player
        } catch {
            self.audioEngine = nil
            self.playerNode = nil
        }
    }

    private func playStartSignal() {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)

        // Відтворюємо гучний синтезований стартовий сигнал (працює навіть у беззвучному режимі)
        if let engine = audioEngine, let player = playerNode {
            if !engine.isRunning {
                try? engine.start()
            }
            if let buffer = makeStartBeepBuffer() {
                player.stop()
                player.scheduleBuffer(buffer, at: nil, options: .interrupts)
                player.play()
                return
            }
        }

        // Резервний системний сигнал
        AudioServicesPlaySystemSound(1057)
    }

    private func makeStartBeepBuffer() -> AVAudioPCMBuffer? {
        let sampleRate: Double = 44100
        let duration: Double = 0.28
        let frameCount = AVAudioFrameCount(sampleRate * duration)

        guard
            let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1),
            let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
            let samples = buffer.floatChannelData?[0]
        else {
            return nil
        }

        buffer.frameLength = frameCount

        let attackSamples = Int(sampleRate * 0.008)
        let releaseSamples = Int(sampleRate * 0.04)
        let total = Int(frameCount)

        for i in 0..<total {
            let t = Double(i) / sampleRate
            // Потужний двочастотний сигнал стартового свистка / гонга (1450 Гц + 2900 Гц)
            let wave = 0.72 * sin(2.0 * .pi * 1450.0 * t) + 0.28 * sin(2.0 * .pi * 2900.0 * t)
            var envelope = 1.0
            if i < attackSamples {
                envelope = Double(i) / Double(max(1, attackSamples))
            } else if i > total - releaseSamples {
                envelope = Double(total - i) / Double(max(1, releaseSamples))
            }
            samples[i] = Float(wave * envelope * 0.95)
        }

        return buffer
    }

    private func speakAndWait(_ text: String, maxWaitSeconds: TimeInterval) async {
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "uk-UA") ?? AVSpeechSynthesisVoice(language: "uk")
        utterance.rate = 0.48
        utterance.volume = 1.0

        await withTaskGroup(of: Void.self) { group in
            group.addTask { @MainActor [weak self] in
                guard let self else { return }
                await withTaskCancellationHandler {
                    await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                        if Task.isCancelled {
                            continuation.resume()
                            return
                        }
                        self.speechContinuation = continuation
                        self.synthesizer.speak(utterance)
                    }
                } onCancel: {
                    Task { @MainActor [weak self] in
                        self?.synthesizer.stopSpeaking(at: .immediate)
                        self?.resumeSpeechContinuationIfNeeded()
                    }
                }
            }
            group.addTask {
                try? await Task.sleep(for: .seconds(maxWaitSeconds))
            }
            // Завершуємо очікування, щойно мовлення закінчиться або спрацює таймаут
            await group.next()
            group.cancelAll()
        }

        resumeSpeechContinuationIfNeeded()
    }

    private func resumeSpeechContinuationIfNeeded() {
        if let continuation = speechContinuation {
            speechContinuation = nil
            continuation.resume()
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            self?.resumeSpeechContinuationIfNeeded()
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            self?.resumeSpeechContinuationIfNeeded()
        }
    }
}
