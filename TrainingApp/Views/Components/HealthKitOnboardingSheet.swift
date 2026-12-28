import SwiftUI

struct HealthKitOnboardingSheet: View {
    let isSyncing: Bool
    let onConnect: () async -> Void
    let onSkip: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    Image(systemName: "heart.text.square.fill")
                        .font(.system(size: 56))
                        .foregroundStyle(.pink.gradient)
                        .padding(.top, 16)

                    VStack(spacing: 8) {
                        Text("Підключити Apple Здоров'я?")
                            .font(.title2.bold())
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)

                        Text("Додаток автоматично підтягуватиме ваш зріст і вагу тіла у профіль та записуватиме тренування.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    VStack(alignment: .leading, spacing: 14) {
                        featureRow(
                            icon: "scalemass.fill",
                            color: .blue,
                            title: "Автоматичний зріст і вага",
                            subtitle: "Актуальна вага тіла одразу використовується для розрахунку потужності стрибків (Вт) та ІМТ."
                        )

                        featureRow(
                            icon: "figure.strengthtraining.functional",
                            color: .green,
                            title: "Живий запис та експорт тренувань",
                            subtitle: "Запускайте функціональне силове або інше тренування з таймером і автоматичним збереженням в Apple Здоров'я."
                        )

                        featureRow(
                            icon: "lock.shield.fill",
                            color: .pink,
                            title: "100% локально та приватно",
                            subtitle: "Усі дані залишаються лише на вашому iPhone — без серверів і хмарних акаунтів."
                        )
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 10) {
                    Button {
                        Task {
                            await onConnect()
                        }
                    } label: {
                        HStack(spacing: 8) {
                            if isSyncing {
                                ProgressView()
                                    .tint(.white)
                            } else {
                                Image(systemName: "heart.fill")
                            }
                            Text("Підключити Apple Здоров'я")
                                .font(.headline)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.pink)
                    .controlSize(.large)
                    .disabled(isSyncing)

                    Button {
                        onSkip()
                    } label: {
                        Text("Вводити дані вручну")
                            .font(.subheadline.weight(.medium))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    .disabled(isSyncing)
                }
                .padding(.horizontal, 24)
                .padding(.top, 10)
                .padding(.bottom, 12)
                .background(.ultraThinMaterial)
            }
            .interactiveDismissDisabled(isSyncing)
        }
    }

    private func featureRow(
        icon: String,
        color: Color,
        title: String,
        subtitle: String
    ) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(color)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
