import SwiftUI

/// Сітка особистих рекордів (PR) за всіма зареєстрованими видами стрибків.
struct JumpPersonalRecordsGrid: View {
    let personalRecordsByJumpID: [String: JumpRecord]
    let bodyWeightKg: Double?

    var body: some View {
        LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: 8),
                GridItem(.flexible(), spacing: 8)
            ],
            spacing: 8
        ) {
            ForEach(JumpRegistry.allJumps, id: \.id) { jump in
                let record = personalRecordsByJumpID[jump.id]
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(jump.shortName)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.secondary)
                        Spacer()
                        if record != nil {
                            Text("PR")
                                .font(.caption2.weight(.bold))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(Color.yellow.opacity(0.25), in: Capsule())
                        }
                    }

                    if let record {
                        Text(jump.formattedHeight(for: record))
                            .font(.headline.monospacedDigit())

                        if let rsiJump = jump as? any RSIMeasurableJump,
                           let rsiValue = rsiJump.rsi(for: record) {
                            Text(rsiJump.formattedRSI(rsiValue))
                                .font(.caption.weight(.semibold).monospacedDigit())
                                .foregroundStyle(.indigo)
                        }

                        if let bodyWeightKg,
                           let watts = jump.peakPowerWatts(heightCm: record.height, bodyWeightKg: bodyWeightKg) {
                            Text("\(Int(watts.rounded())) Вт")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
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
