import PhotosUI
import SwiftUI

struct JumpVideoMeasurementSection: View {
    @Bindable var analyzer: JumpVideoAnalyzer
    let selectedJump: any JumpProtocol
    let contactTimeSeconds: Double?
    let bodyWeightKg: Double?
    let onSaveMeasurement: (_ heightCm: Double, _ flightTime: Double) -> Void

    var body: some View {
        VideoFrameScrubberSection(
            scrubber: analyzer.scrubber,
            pickButtonTitle: "Вибрати відео стрибка",
            emptyHintText: "Оберіть відео стрибка (бажано 60–240 к/с), прогорніть по кадрах та позначте момент відриву і приземлення."
        ) { item in
            await analyzer.loadVideo(from: item)
        } controlsContent: {
            markerButtons
            measurementSummary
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
                        Text("\(SprintStopwatch.formatPreciseSeconds(takeoff)) с")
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
                        Text("\(SprintStopwatch.formatPreciseSeconds(landing)) с")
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
                        Text("\(SprintStopwatch.formatPreciseSeconds(flight)) с")
                            .font(.headline.monospacedDigit())
                    }

                    Spacer()

                    if let rsiJump = selectedJump as? any RSIMeasurableJump,
                       let rsiValue = rsiJump.calculateRSI(heightCm: heightCm, contactTime: contactTimeSeconds) {
                        VStack(alignment: .center, spacing: 2) {
                            Text("Розрахований RSI")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(rsiJump.formattedRSI(rsiValue))
                                .font(.headline.monospacedDigit())
                                .foregroundStyle(.indigo)
                        }
                        Spacer()
                    }

                    VStack(alignment: .trailing, spacing: 2) {
                        Text("Розрахована висота")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(String(format: "%.1f см", heightCm))
                            .font(.headline.monospacedDigit())
                            .foregroundStyle(.blue)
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
