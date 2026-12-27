import SwiftUI

/// Сітка найкращих результатів спринтів за дистанціями.
struct SprintPersonalRecordsGrid: View {
    let bestSprintsByDistance: [Double: SprintRecord]

    private var distances: [Double] {
        StatusAnalytics.personalRecordDistances(for: bestSprintsByDistance)
    }

    var body: some View {
        LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: 8),
                GridItem(.flexible(), spacing: 8)
            ],
            spacing: 8
        ) {
            ForEach(distances, id: \.self) { distance in
                let best = bestSprintsByDistance[distance]
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(SprintHistoryRow.formatDistance(distance)) м")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                    if let best {
                        Text("\(SprintStopwatch.formatTime(best.time)) с")
                            .font(.headline.monospacedDigit())
                        Text(String(format: "%.2f м/с", best.averageSpeedMPS))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    } else {
                        Text("—")
                            .font(.headline)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10))
            }
        }
        .padding(.vertical, 4)
    }
}
