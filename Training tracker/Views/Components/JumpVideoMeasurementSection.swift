import PhotosUI
import SwiftUI

struct JumpVideoMeasurementSection: View {
    @Bindable var analyzer: JumpVideoAnalyzer
    let selectedJump: any JumpProtocol
    let contactTimeSeconds: Double?
    let bodyWeightKg: Double?
    let onSaveMeasurement: (_ heightCm: Double, _ flightTime: Double) -> Void

    @State private var selectedVideoItem: PhotosPickerItem?

    var body: some View {
        let hasVideo = analyzer.hasVideo
        VStack(alignment: .leading, spacing: 12) {
            PhotosPicker(
                selection: $selectedVideoItem,
                matching: .videos,
                photoLibrary: .shared()
            ) {
                Label(
                    hasVideo ? "Обрати інше відео" : "Вибрати відео стрибка",
                    systemImage: "video.badge.plus"
                )
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .onChange(of: selectedVideoItem) { _, newItem in
                guard let newItem else { return }
                Task {
                    await analyzer.loadVideo(from: newItem)
                }
            }

            if analyzer.isLoadingVideo {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Завантаження відео та кадрів...")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 16)
            } else if let error = analyzer.errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
            } else if analyzer.hasVideo {
                videoFramePreview
                timelineControls
                markerButtons
                measurementSummary
            } else {
                Text("Оберіть відео стрибка (бажано 60–240 к/с), прогорніть по кадрах та позначте момент відриву і приземлення.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var videoFramePreview: some View {
        ZStack(alignment: .topLeading) {
            if let image = analyzer.currentFrameImage {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity)
                    .frame(maxHeight: 280)
                    .background(Color.black)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            } else {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.black.opacity(0.85))
                    .frame(height: 220)
                    .overlay {
                        ProgressView()
                            .tint(.white)
                    }
            }

            HStack(spacing: 6) {
                Text(String(format: "%.3f с", analyzer.currentTimeSeconds))
                    .font(.caption.monospacedDigit().weight(.semibold))
                Text("•")
                Text("\(Int(analyzer.frameRate.rounded())) к/с")
                    .font(.caption.monospacedDigit())
                Text("•")
                Text("Кадр \(analyzer.currentFrameIndex)/\(analyzer.totalFramesEstimate)")
                    .font(.caption.monospacedDigit())
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(.ultraThinMaterial, in: Capsule())
            .padding(8)
        }
    }

    private var timelineControls: some View {
        VStack(spacing: 8) {
            Slider(
                value: Binding(
                    get: { analyzer.currentTimeSeconds },
                    set: { analyzer.seek(to: $0) }
                ),
                in: 0...max(analyzer.durationSeconds, 0.01)
            )

            HStack(spacing: 8) {
                Button("-5") {
                    analyzer.stepFrames(-5)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button("-1 кадр") {
                    analyzer.stepFrames(-1)
                }
                .buttonStyle(.bordered)
                .frame(maxWidth: .infinity)

                Button("+1 кадр") {
                    analyzer.stepFrames(1)
                }
                .buttonStyle(.bordered)
                .frame(maxWidth: .infinity)

                Button("+5") {
                    analyzer.stepFrames(5)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
    }

    private var markerButtons: some View {
        HStack(spacing: 10) {
            Button {
                analyzer.markTakeoff()
            } label: {
                VStack(spacing: 2) {
                    Text("Позначити відрив")
                        .font(.subheadline.weight(.semibold))
                    if let takeoff = analyzer.takeoffTime {
                        Text(String(format: "%.3f с", takeoff))
                            .font(.caption.monospacedDigit())
                    } else {
                        Text("Не задано")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
            }
            .buttonStyle(.bordered)
            .tint(analyzer.takeoffTime == nil ? .blue : .green)

            Button {
                analyzer.markLanding()
            } label: {
                VStack(spacing: 2) {
                    Text("Позначити приземлення")
                        .font(.subheadline.weight(.semibold))
                    if let landing = analyzer.landingTime {
                        Text(String(format: "%.3f с", landing))
                            .font(.caption.monospacedDigit())
                    } else {
                        Text("Не задано")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
            }
            .buttonStyle(.bordered)
            .tint(analyzer.landingTime == nil ? .blue : .orange)
        }
    }

    @ViewBuilder
    private var measurementSummary: some View {
        if let takeoff = analyzer.takeoffTime,
           let landing = analyzer.landingTime,
           landing <= takeoff {
            Text("Момент приземлення має бути пізніше за момент відриву.")
                .font(.caption)
                .foregroundStyle(.red)
        } else if let flight = analyzer.flightTime,
                  let heightCm = analyzer.calculatedHeightCm {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Час польоту")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(String(format: "%.3f с", flight))
                            .font(.headline.monospacedDigit())
                    }
                    Spacer()

                    // Перевірка за інтерфейсом: для стрибків із контактом на землі виводимо RSI замість висоти
                    if let rsiJump = selectedJump as? any RSIMeasurableJump {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("Розрахований RSI")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            if let rsiValue = rsiJump.calculateRSI(heightCm: heightCm, contactTime: contactTimeSeconds) {
                                Text(rsiJump.formattedRSI(rsiValue))
                                    .font(.headline.monospacedDigit())
                                    .foregroundStyle(.indigo)
                            } else {
                                Text("Вкажіть час контакту")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.orange)
                            }
                        }
                    } else {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("Розрахована висота")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(String(format: "%.1f см", heightCm))
                                .font(.headline.monospacedDigit())
                                .foregroundStyle(.blue)
                        }
                    }
                }

                if let weight = bodyWeightKg,
                   let watts = selectedJump.peakPowerWatts(heightCm: heightCm, bodyWeightKg: weight) {
                    Text("Пікова потужність (Sayers): \(Int(watts.rounded())) Вт")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Button {
                    onSaveMeasurement(heightCm, flight)
                } label: {
                    Label("Зберегти замір з відео", systemImage: "checkmark.circle.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(10)
            .background(Color.blue.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
        }
    }
}
