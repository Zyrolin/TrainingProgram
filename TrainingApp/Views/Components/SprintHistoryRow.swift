import SwiftUI

/// Рядок історії забігу (дистанція, PR, час, швидкість, пік, спліти, нотатка).
struct SprintHistoryRow: View {
    let sprint: SprintRecord
    let isPersonalRecord: Bool

    var body: some View {
        let segments = SprintAnalytics.buildSegments(for: sprint)
        let peak = segments.count > 1 ? SprintAnalytics.peakSegment(in: segments) : nil

        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center) {
                Text("\(Self.formatDistance(sprint.distance)) м")
                    .font(.headline)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.blue.opacity(0.12), in: RoundedRectangle(cornerRadius: 6))
                    .foregroundStyle(.blue)

                if isPersonalRecord {
                    Label("PR", systemImage: "trophy.fill")
                        .font(.caption.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.orange.opacity(0.18), in: Capsule())
                        .foregroundStyle(.orange)
                }

                Spacer()

                Text("\(SprintStopwatch.formatTime(sprint.time)) с")
                    .font(.title3.bold().monospacedDigit())
                    .foregroundStyle(.primary)
            }

            HStack {
                Text(
                    String(
                        format: "%.2f м/с • %.1f км/год",
                        sprint.averageSpeedMPS,
                        sprint.averageSpeedKMH
                    )
                )
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.primary)

                Spacer()

                Text(sprint.date.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 8) {
                Text(sprint.startType.rawValue)
                Text("•")
                Text(sprint.surface.rawValue)
                if let peak {
                    Text("•")
                    Text(String(format: "Пік: %.2f м/с (%@)", peak.speedMPS, peak.rangeTitle))
                        .foregroundStyle(.orange)
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            if !sprint.splits.isEmpty {
                let splitsText = sprint.splits
                    .map { SprintStopwatch.formatTime($0) }
                    .joined(separator: " • ")
                Text("Спліти: \(splitsText)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.indigo)
            }

            if let notes = sprint.notes, !notes.isEmpty {
                Text(notes)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    static func formatDistance(_ value: Double) -> String {
        if value.truncatingRemainder(dividingBy: 1) == 0 {
            return String(Int(value))
        }
        return String(format: "%.1f", value)
    }
}
