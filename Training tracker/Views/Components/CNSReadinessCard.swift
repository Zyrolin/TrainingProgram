import SwiftUI

/// Картка готовності ЦНС за динамікою CMJ (або підказка, якщо даних замало).
struct CNSReadinessCard: View {
    let readiness: CNSReadinessSummary?

    var body: some View {
        if let readiness {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: readiness.level.iconName)
                    .font(.title2)
                    .foregroundStyle(readiness.level.color)

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Готовність ЦНС (CMJ)")
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        Text(String(format: "%+.1f%%", readiness.percentDeviation))
                            .font(.subheadline.bold().monospacedDigit())
                            .foregroundStyle(readiness.level.color)
                    }

                    Text(readiness.level.title)
                        .font(.headline)
                        .foregroundStyle(readiness.level.color)

                    Text(readiness.level.recommendation)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Text(
                        String(
                            format: "Останній: %.1f см • Середній (%d дн.): %.1f см",
                            readiness.latestCMJ,
                            readiness.windowDays,
                            readiness.baselineAverage
                        )
                    )
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)
        } else {
            HStack(spacing: 10) {
                Image(systemName: "waveform.path.ecg")
                    .foregroundStyle(.secondary)
                Text("Додайте щонайменше 2 заміри CMJ, щоб відстежувати готовність та втому ЦНС.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 2)
        }
    }
}
