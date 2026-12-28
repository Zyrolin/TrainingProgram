import SwiftUI

/// Картка індексу пружності EUR (CMJ / SJ).
struct EURSummaryCard: View {
    let eur: EURSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Label("Індекс пружності EUR (CMJ / SJ)", systemImage: "spring")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(String(format: "%.2f (%+.1f%%)", eur.ratio, eur.percentGain))
                    .font(.subheadline.bold().monospacedDigit())
                    .foregroundStyle(eur.level.color)
            }

            Text(eur.level.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(eur.level.color)

            Text(eur.level.recommendation)
                .font(.caption)
                .foregroundStyle(.secondary)

            Text(String(format: "Кращий CMJ: %.1f см • Кращий SJ: %.1f см", eur.bestCMJ, eur.bestSJ))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }
}
