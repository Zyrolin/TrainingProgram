import Foundation
import PhotosUI
import SwiftUI

struct SprintVideoMeasurementSection: View {
    @Bindable var analyzer: SprintVideoAnalyzer
    let activeDistance: Double?
    @Binding var splitDistancesInput: String
    @Binding var runNotes: String
    let onSaveMeasurement: (_ elapsed: Double, _ splits: [Double]) -> Void

    private var previewSegments: [SprintSplitSegment] {
        guard let distance = activeDistance,
              distance > 0,
              let elapsed = analyzer.totalElapsedTime,
              elapsed > 0 else {
            return []
        }
        let splits = analyzer.relativeSplits
        guard !splits.isEmpty else { return [] }
        let parsedMarks = SprintAnalytics.parseSplitDistanceMarks(
            splitDistancesInput,
            expectedCount: splits.count,
            totalDistance: distance
        )
        return SprintAnalytics.buildSegments(
            totalDistance: distance,
            totalTime: elapsed,
            splits: splits,
            splitDistances: parsedMarks
        )
    }

    var body: some View {
        VideoFrameScrubberSection(
            scrubber: analyzer.scrubber,
            pickButtonTitle: "Вибрати відео забігу",
            emptyHintText: "Оберіть відео забігу (бажано 60–240 к/с), прогорніть по кадрах та позначте момент старту, проміжні спліти (за потреби) і фініш."
        ) { item in
            await analyzer.loadVideo(from: item)
        } controlsContent: {
            markerButtons
            splitsListSection
            measurementSummary
        }
    }

    private var markerButtons: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                Button {
                    analyzer.markStart()
                } label: {
                    VStack(spacing: 2) {
                        Text("Позначити старт")
                            .font(.subheadline.weight(.semibold))
                        if let start = analyzer.startTime {
                            Text("\(SprintStopwatch.formatPreciseSeconds(start)) с")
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
                .tint(analyzer.startTime == nil ? .blue : .green)

                Button {
                    analyzer.markFinish()
                } label: {
                    VStack(spacing: 2) {
                        Text("Позначити фініш")
                            .font(.subheadline.weight(.semibold))
                        if let finish = analyzer.finishTime {
                            Text("\(SprintStopwatch.formatPreciseSeconds(finish)) с")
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
                .tint(analyzer.finishTime == nil ? .blue : .orange)
            }

            HStack(spacing: 10) {
                Button {
                    analyzer.addSplitAtCurrentFrame()
                } label: {
                    Label("Додати спліт на кадрі", systemImage: "flag.badge.ellipsis")
                        .font(.subheadline.weight(.medium))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(.indigo)

                if analyzer.startTime != nil || analyzer.finishTime != nil || !analyzer.splitTimestamps.isEmpty {
                    Button(role: .destructive) {
                        analyzer.resetMarkers()
                    } label: {
                        Label("Очистити", systemImage: "arrow.counterclockwise")
                            .font(.subheadline)
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
    }

    @ViewBuilder
    private var splitsListSection: some View {
        if !analyzer.splitTimestamps.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text("Проміжні спліти на відео")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                ForEach(Array(analyzer.splitTimestamps.enumerated()), id: \.offset) { index, rawTimestamp in
                    HStack {
                        Text("Спліт \(index + 1)")
                            .font(.subheadline.weight(.medium))

                        Spacer()

                        if let start = analyzer.startTime, rawTimestamp > start {
                            Text("\(SprintStopwatch.formatTime(rawTimestamp - start)) с")
                                .font(.subheadline.monospacedDigit().weight(.semibold))
                                .foregroundStyle(.indigo)
                        }

                        Text("(кадр \(SprintStopwatch.formatPreciseSeconds(rawTimestamp)) с)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)

                        Button(role: .destructive) {
                            analyzer.removeSplit(at: index)
                        } label: {
                            Image(systemName: "minus.circle.fill")
                                .foregroundStyle(.red)
                        }
                        .buttonStyle(.borderless)
                    }
                }

                TextField(
                    "Відмітки сплітів у м через пробіл, напр. 10 20 (опц.)",
                    text: $splitDistancesInput
                )
                .textFieldStyle(.roundedBorder)
            }
            .padding(10)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10))
        }
    }

    @ViewBuilder
    private var measurementSummary: some View {
        if let validationError = analyzer.validationErrorMessage {
            Text(validationError)
                .font(.caption)
                .foregroundStyle(.red)
        } else if let elapsed = analyzer.totalElapsedTime {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Час забігу")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("\(SprintStopwatch.formatTime(elapsed)) с")
                            .font(.title3.bold().monospacedDigit())
                        Text("Точно: \(SprintStopwatch.formatPreciseSeconds(elapsed)) с")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    if let distance = activeDistance, distance > 0 {
                        let speedMPS = distance / elapsed
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("Середня швидкість")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(String(format: "%.2f м/с", speedMPS))
                                .font(.headline.monospacedDigit())
                                .foregroundStyle(.blue)
                            Text(String(format: "%.1f км/год", speedMPS * 3.6))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                if previewSegments.count > 1 {
                    Divider()
                    let peak = SprintAnalytics.peakSegment(in: previewSegments)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Аналіз відрізків")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)

                        ForEach(previewSegments) { segment in
                            HStack {
                                Text(segment.rangeTitle)
                                    .font(.caption.weight(.medium))
                                if peak?.index == segment.index {
                                    Text("Пік")
                                        .font(.caption2.bold())
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 1)
                                        .background(Color.orange.opacity(0.2), in: Capsule())
                                        .foregroundStyle(.orange)
                                }
                                Spacer()
                                Text("+\(SprintStopwatch.formatTime(segment.segmentTime)) с")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                                Text(String(format: "%.2f м/с", segment.speedMPS))
                                    .font(.caption.monospacedDigit().weight(.semibold))
                                    .foregroundStyle(.blue)
                            }
                        }
                    }
                }

                TextField("Нотатка до забігу (необов'язково)", text: $runNotes)
                    .textFieldStyle(.roundedBorder)

                Button {
                    onSaveMeasurement(elapsed, analyzer.relativeSplits)
                } label: {
                    Label("Зберегти забіг з відео", systemImage: "checkmark.circle.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(10)
            .background(Color.blue.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
        }
    }
}
