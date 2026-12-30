import Charts
import Foundation
import SwiftUI

/// Візуальна картка та 7-денна діаграма інтегральної готовності атлета (сон, ВСР, ЧСС спокою з Apple Здоров'я + ЦНС і навантаження).
struct AthleteReadinessChartCard: View {
    let assessment: AthleteReadinessAssessment
    let isHealthKitAvailable: Bool
    let isAutoSyncEnabled: Bool
    let isSyncing: Bool
    let recoveryStatusMessage: String?
    let onRefreshHealthKit: () -> Void
    let onOpenHealthAccessSettings: () -> Void

    @State private var chartMode: ReadinessChartMode = .readiness

    private var effectiveChartMode: ReadinessChartMode {
        if chartMode == .sleep && !assessment.hasSleepSeries {
            return .readiness
        }
        return chartMode
    }

    private var sleepAxisUpperBound: Double {
        let maxRecorded = assessment.dailyPoints.compactMap(\.sleepHours).max() ?? 8.0
        return max(10.0, (maxRecorded + 1.0).rounded(.up))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            headerSection

            healthMetricsGrid

            if assessment.hasSleepSeries {
                Picker("Режим діаграми", selection: $chartMode) {
                    ForEach(ReadinessChartMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
            }

            if effectiveChartMode == .sleep {
                sleepBarChart
            } else {
                readinessLineChart
            }

            componentPillsRow

            if !assessment.hasHealthKitRecoveryData && isHealthKitAvailable {
                VStack(alignment: .leading, spacing: 8) {
                    Button {
                        onRefreshHealthKit()
                    } label: {
                        HStack(spacing: 6) {
                            if isSyncing {
                                ProgressView()
                                    .controlSize(.small)
                            } else {
                                Image(systemName: "heart.text.square.fill")
                            }
                            Text(
                                isAutoSyncEnabled
                                    ? "Перевірити дані сну та відновлення"
                                    : "Підтягнути сон і відновлення з Apple Здоров'я"
                            )
                            .font(.caption.weight(.semibold))
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(.pink)
                    .controlSize(.small)
                    .disabled(isSyncing)

                    if let recoveryStatusMessage, !recoveryStatusMessage.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(recoveryStatusMessage)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)

                            Button {
                                onOpenHealthAccessSettings()
                            } label: {
                                Label("Відкрити додаток «Здоров'я»", systemImage: "arrow.up.forward.app.fill")
                                    .font(.caption2.weight(.semibold))
                            }
                            .buttonStyle(.borderless)
                            .tint(.pink)
                        }
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
                    }
                }
            }
        }
        .padding(.vertical, 6)
    }

    // MARK: - Заголовок та кільце індексу

    private var headerSection: some View {
        HStack(alignment: .center, spacing: 14) {
            ZStack {
                Circle()
                    .stroke(Color(.tertiarySystemFill), lineWidth: 7)

                Circle()
                    .trim(from: 0, to: CGFloat(assessment.overallScore) / 100.0)
                    .stroke(
                        assessment.level.color.gradient,
                        style: StrokeStyle(lineWidth: 7, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))

                VStack(spacing: 0) {
                    Text("\(assessment.overallScore)")
                        .font(.title3.bold().monospacedDigit())
                        .foregroundStyle(assessment.level.color)
                    Text("/100")
                        .font(.system(size: 10, weight: .medium).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 62, height: 62)

            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .center) {
                    Text("Індекс готовності")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)

                    Spacer()

                    if isHealthKitAvailable && assessment.hasHealthKitRecoveryData {
                        Button {
                            onRefreshHealthKit()
                        } label: {
                            if isSyncing {
                                ProgressView()
                                    .controlSize(.mini)
                            } else {
                                Image(systemName: "arrow.clockwise")
                                    .font(.caption.weight(.semibold))
                            }
                        }
                        .buttonStyle(.borderless)
                        .disabled(isSyncing)
                        .accessibilityLabel("Оновити дані сну та відновлення з Apple Здоров'я")
                    }
                }

                Text(assessment.level.title)
                    .font(.headline)
                    .foregroundStyle(assessment.level.color)

                Text(assessment.level.recommendation)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - Плитки сну, ВСР та ЧСС спокою

    private var healthMetricsGrid: some View {
        HStack(spacing: 8) {
            recoveryMetricTile(
                icon: "bed.double.fill",
                tint: .indigo,
                title: "Сон",
                value: assessment.latestSleepHours.map { String(format: "%.1f год", $0) } ?? "—",
                subtitle: assessment.averageSleepHours.map { String(format: "сер. %.1f год", $0) } ?? "Apple Здоров'я"
            )

            recoveryMetricTile(
                icon: "waveform.path.ecg",
                tint: .teal,
                title: "ВСР",
                value: assessment.latestHRVms.map { String(format: "%.0f мс", $0) } ?? "—",
                subtitle: assessment.baselineHRVms.map { String(format: "норма %.0f мс", $0) } ?? "SDNN"
            )

            recoveryMetricTile(
                icon: "heart.fill",
                tint: .pink,
                title: "Пульс спокою",
                value: assessment.latestRestingHRBpm.map { String(format: "%.0f уд/хв", $0) } ?? "—",
                subtitle: assessment.baselineRestingHRBpm.map { String(format: "норма %.0f", $0) } ?? "ЧСС"
            )
        }
    }

    private func recoveryMetricTile(
        icon: String,
        tint: Color,
        title: String,
        value: String,
        subtitle: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.caption2)
                    .foregroundStyle(tint)
                Text(title)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Text(value)
                .font(.subheadline.bold().monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Text(subtitle)
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10))
    }

    // MARK: - Swift Charts: 7-денна динаміка готовності та сну

    private var readinessLineChart: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Динаміка готовності за 7 днів")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)

            Chart {
                RuleMark(y: .value("Робочий поріг", 60))
                    .foregroundStyle(.secondary.opacity(0.4))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))

                ForEach(assessment.dailyPoints) { point in
                    AreaMark(
                        x: .value("День", point.date, unit: .day),
                        y: .value("Готовність", point.readinessScore)
                    )
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [assessment.level.color.opacity(0.28), assessment.level.color.opacity(0.02)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                    LineMark(
                        x: .value("День", point.date, unit: .day),
                        y: .value("Готовність", point.readinessScore)
                    )
                    .interpolationMethod(.catmullRom)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .foregroundStyle(assessment.level.color)

                    PointMark(
                        x: .value("День", point.date, unit: .day),
                        y: .value("Готовність", point.readinessScore)
                    )
                    .symbolSize(36)
                    .foregroundStyle(point.level.color)
                }
            }
            .chartYScale(domain: 0...100)
            .chartXAxis {
                AxisMarks(values: .stride(by: .day)) { _ in
                    AxisGridLine()
                    AxisValueLabel(format: .dateTime.day().month(.twoDigits), centered: true)
                }
            }
            .frame(height: 155)
        }
    }

    private var sleepBarChart: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Тривалість сну за 7 днів (ціль — 8 год)")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)

            Chart {
                RuleMark(y: .value("Ціль сну", 8.0))
                    .foregroundStyle(Color.indigo.opacity(0.55))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))

                ForEach(assessment.dailyPoints) { point in
                    let hours = point.sleepHours ?? 0
                    BarMark(
                        x: .value("День", point.date, unit: .day),
                        y: .value("Сон (год)", hours)
                    )
                    .cornerRadius(5)
                    .foregroundStyle(hours >= 7.0 ? Color.indigo.gradient : Color.orange.gradient)
                }
            }
            .chartYScale(domain: 0...sleepAxisUpperBound)
            .chartXAxis {
                AxisMarks(values: .stride(by: .day)) { _ in
                    AxisValueLabel(format: .dateTime.day().month(.twoDigits), centered: true)
                }
            }
            .frame(height: 155)
        }
    }

    // MARK: - Складові оцінки

    private var componentPillsRow: some View {
        HStack(spacing: 6) {
            if let sleepScore = assessment.sleepComponentScore {
                componentBadge(title: "Сон", score: sleepScore)
            }
            if let recoveryScore = assessment.recoveryComponentScore {
                componentBadge(title: "Відновлення", score: recoveryScore)
            }
            if let cnsScore = assessment.cnsComponentScore {
                componentBadge(title: "ЦНС", score: cnsScore)
            }
            componentBadge(title: "Баланс", score: assessment.loadComponentScore)
        }
    }

    private func componentBadge(title: String, score: Int) -> some View {
        let level = AthleteReadinessLevel.from(score: score)
        return HStack(spacing: 4) {
            Circle()
                .fill(level.color)
                .frame(width: 6, height: 6)
            Text("\(title) \(score)")
                .font(.caption2.weight(.medium).monospacedDigit())
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(Color(.secondarySystemFill), in: Capsule())
    }
}
