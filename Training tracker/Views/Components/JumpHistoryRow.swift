import SwiftUI

/// Рядок історії заміру стрибка (тип, висота, RSI, політ/контакт, потужність, нотатка).
struct JumpHistoryRow: View {
    let jumpRecord: JumpRecord
    let isPersonalRecord: Bool
    let bodyWeightKg: Double?

    var body: some View {
        let jump = jumpRecord.jumpDefinition

        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(jumpRecord.date, format: .dateTime.day().month().year())
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if isPersonalRecord {
                    Text("PR")
                        .font(.caption2.bold())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.yellow.opacity(0.28), in: Capsule())
                }
            }

            HStack(spacing: 8) {
                Text(jump.title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                Spacer()

                if let rsiJump = jump as? any RSIMeasurableJump,
                   let rsiValue = rsiJump.rsi(for: jumpRecord) {
                    Text(rsiJump.formattedRSI(rsiValue))
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.indigo)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.indigo.opacity(0.12), in: Capsule())
                }

                Text(jump.formattedHeight(for: jumpRecord))
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(.primary)
            }

            HStack(spacing: 12) {
                if let flight = jumpRecord.flightTime {
                    Text(String(format: "Політ: %.3f с", flight))
                }
                if jump is any GroundContactJump, let contact = jumpRecord.contactTime {
                    Text(String(format: "Контакт: %.3f с", contact))
                }
                if let bodyWeightKg,
                   let watts = jump.peakPowerWatts(heightCm: jumpRecord.height, bodyWeightKg: bodyWeightKg) {
                    Text("\(Int(watts.rounded())) Вт")
                }
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)

            if let notes = jumpRecord.notes, !notes.isEmpty {
                Text(notes)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}
