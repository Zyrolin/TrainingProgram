import Foundation
import SwiftUI

/// Вбудована секція ручного вводу спринтерського забігу всередині `SprintView` (аналогічно режиму «Ручний» у стрибках).
struct SprintManualMeasurementSection: View {
    let activeDistance: Double?
    @Binding var runNotes: String
    let onValidationError: (String) -> Void
    let onSaveRun: (_ elapsed: Double, _ date: Date, _ splits: [Double], _ splitDistances: [Double]?) -> Bool

    @State private var timeInput: String = ""
    @State private var runDate: Date = Date()
    @State private var draftSplits: [SprintDraftSplit] = []
    @State private var newSplitTimeInput: String = ""
    @State private var newSplitDistanceInput: String = ""

    private var parsedTime: Double? {
        guard let value = SprintStopwatch.parseDecimal(timeInput), value > 0 else {
            return nil
        }
        return value
    }

    private var extractedSplitArrays: (splits: [Double], splitDistances: [Double]?) {
        SprintDraftSplit.extractArrays(from: draftSplits)
    }

    private var previewSegments: [SprintSplitSegment] {
        guard let distance = activeDistance,
              let time = parsedTime,
              distance > 0,
              time > 0 else {
            return []
        }
        let extracted = extractedSplitArrays
        return SprintAnalytics.buildSegments(
            totalDistance: distance,
            totalTime: time,
            splits: extracted.splits,
            splitDistances: extracted.splitDistances
        )
    }

    var body: some View {
        HStack {
            Text("Час забігу (с)")
            Spacer()
            TextField("4.15", text: $timeInput)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .textFieldStyle(.roundedBorder)
                .frame(maxWidth: 120)
        }

        if let distance = activeDistance,
           let time = parsedTime,
           distance > 0 {
            let mps = distance / time
            HStack {
                Text("Середня швидкість")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(String(format: "%.2f м/с • %.1f км/год", mps, mps * 3.6))
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.blue)
            }
        }

        DatePicker(
            "Дата та час",
            selection: $runDate,
            displayedComponents: [.date, .hourAndMinute]
        )

        VStack(alignment: .leading, spacing: 8) {
            Text("Проміжні спліти (необов'язково)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            if !draftSplits.isEmpty {
                ForEach(Array(draftSplits.enumerated()), id: \.element.id) { index, split in
                    HStack {
                        Text("Спліт \(index + 1)")
                            .font(.subheadline.weight(.medium))

                        if let mark = split.distanceMark {
                            Text("(\(SprintSplitSegment.formatMeters(mark)) м)")
                                .font(.caption)
                                .foregroundStyle(.blue)
                        }

                        Spacer()

                        Text("\(SprintStopwatch.formatTime(split.cumulativeTime)) с")
                            .font(.subheadline.monospacedDigit())

                        Button(role: .destructive) {
                            draftSplits.removeAll { $0.id == split.id }
                        } label: {
                            Image(systemName: "minus.circle.fill")
                                .foregroundStyle(.red)
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Видалити спліт \(index + 1)")
                    }
                }
            }

            HStack(spacing: 8) {
                TextField("Час, с (1.85)", text: $newSplitTimeInput)
                    .keyboardType(.decimalPad)
                    .textFieldStyle(.roundedBorder)

                TextField("Метри (опц.)", text: $newSplitDistanceInput)
                    .keyboardType(.decimalPad)
                    .textFieldStyle(.roundedBorder)

                Button("Додати") {
                    addSplit()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(SprintStopwatch.parseDecimal(newSplitTimeInput) == nil)
            }
        }
        .padding(.vertical, 2)

        if previewSegments.count > 1 {
            VStack(alignment: .leading, spacing: 6) {
                Text("Відрізки забігу")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                ForEach(previewSegments) { segment in
                    HStack {
                        Text(segment.rangeTitle)
                            .font(.caption.weight(.medium))
                        Spacer()
                        Text("+\(SprintStopwatch.formatTime(segment.segmentTime)) с")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                        Text(String(format: "%.2f м/с", segment.speedMPS))
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .foregroundStyle(.blue)
                    }
                }
            }
            .padding(.vertical, 2)
        }

        TextField("Нотатка до забігу (необов'язково)", text: $runNotes)
            .textFieldStyle(.roundedBorder)

        Button {
            submitManualRun()
        } label: {
            Label("Зберегти забіг", systemImage: "checkmark.circle.fill")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
        }
        .buttonStyle(.borderedProminent)
    }

    private func addSplit() {
        AthleteProfile.dismissKeyboard()

        guard let splitTime = SprintStopwatch.parseDecimal(newSplitTimeInput), splitTime > 0 else {
            onValidationError("Введіть коректний час спліту більше 0 с.")
            return
        }

        if let totalTime = parsedTime, splitTime >= totalTime {
            onValidationError("Час спліту має бути меншим за загальний час забігу.")
            return
        }

        let trimmedMark = newSplitDistanceInput.trimmingCharacters(in: .whitespacesAndNewlines)
        var parsedMark: Double?
        if !trimmedMark.isEmpty {
            guard let mark = SprintStopwatch.parseDecimal(trimmedMark), mark > 0 else {
                onValidationError("Введіть коректну відмітку спліту більше 0 м.")
                return
            }
            if let totalDistance = activeDistance, totalDistance > 0, mark >= totalDistance {
                onValidationError("Відмітка спліту має бути меншою за загальну дистанцію.")
                return
            }
            parsedMark = mark
        }

        draftSplits.append(SprintDraftSplit(cumulativeTime: splitTime, distanceMark: parsedMark))
        draftSplits.sort { $0.cumulativeTime < $1.cumulativeTime }
        newSplitTimeInput = ""
        newSplitDistanceInput = ""
    }

    private func submitManualRun() {
        AthleteProfile.dismissKeyboard()

        guard let distance = activeDistance, distance > 0 else {
            onValidationError("Оберіть або введіть коректну дистанцію більше 0 м.")
            return
        }
        guard let time = parsedTime, time > 0 else {
            onValidationError("Введіть коректний час забігу більше 0 с.")
            return
        }

        let extracted = extractedSplitArrays
        if extracted.splits.contains(where: { $0 >= time }) {
            onValidationError("Усі спліти мають бути меншими за загальний час забігу.")
            return
        }

        if let marks = extracted.splitDistances,
           !SprintAnalytics.areValidIncreasingMarks(marks, totalDistance: distance) {
            onValidationError("Відмітки дистанції сплітів мають зростати та бути меншими за загальну дистанцію.")
            return
        }

        if onSaveRun(time, runDate, extracted.splits, extracted.splitDistances) {
            timeInput = ""
            runDate = Date()
            draftSplits = []
            newSplitTimeInput = ""
            newSplitDistanceInput = ""
        }
    }
}
