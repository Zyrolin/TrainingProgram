import Foundation
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Компактна кнопка-меню резервного копіювання (експорт/імпорт/локальна автокопія), суто офлайн.
struct BackupMenuButton: View {
    @Environment(\.modelContext) private var modelContext

    let dataSignature: String

    @State private var exportFormat: BackupExportFormat = .json
    @State private var exportDocument: BackupExportDocument?
    @State private var exportFilename: String = ""
    @State private var isShowingExporter = false
    @State private var isShowingImporter = false

    @State private var preparedShareURL: URL?
    @State private var latestAutoBackupURL: URL?
    @State private var lastAutoBackupDate: Date?
    @State private var statusMessage: String?
    @State private var isErrorStatus = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Menu {
                Section("Експорт") {
                    ForEach(BackupExportFormat.allCases) { format in
                        Button {
                            startFileExport(format)
                        } label: {
                            Label("Зберегти у Файли (\(format.rawValue))", systemImage: "square.and.arrow.down")
                        }
                    }

                    if let preparedShareURL {
                        ShareLink(item: preparedShareURL) {
                            Label("Поділитися копією (JSON)", systemImage: "square.and.arrow.up")
                        }
                    }
                }

                Section("Відновлення") {
                    Button {
                        isShowingImporter = true
                    } label: {
                        Label("Імпортувати з файлу (JSON або CSV)", systemImage: "tray.and.arrow.down")
                    }

                    if let latestAutoBackupURL {
                        Button {
                            restoreFromAutoBackup(latestAutoBackupURL)
                        } label: {
                            Label("Відновити з останньої автокопії", systemImage: "arrow.counterclockwise.circle")
                        }
                    }
                }

                Section("Локальна автокопія") {
                    Button {
                        createLocalBackupNow()
                    } label: {
                        Label("Створити локальну копію зараз", systemImage: "clock.arrow.circlepath")
                    }
                }
            } label: {
                HStack {
                    Label("Резервна копія", systemImage: "externaldrive.badge.checkmark")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.bordered)

            Text(autoBackupCaption)
                .font(.caption)
                .foregroundStyle(.secondary)

            if let statusMessage {
                Text(statusMessage)
                    .font(.caption)
                    .foregroundStyle(isErrorStatus ? .red : .green)
            }
        }
        .padding(.vertical, 2)
        .onAppear {
            refreshAutoBackupState()
            refreshShareFile()
        }
        .onChange(of: dataSignature) { _, _ in
            refreshShareFile()
        }
        .fileExporter(
            isPresented: $isShowingExporter,
            document: exportDocument,
            contentType: exportFormat.contentType,
            defaultFilename: exportFilename
        ) { result in
            switch result {
            case .success:
                showStatus("Резервну копію (\(exportFormat.rawValue)) збережено у Файли.", isError: false)
            case .failure(let error):
                showStatus("Помилка збереження файлу: \(error.localizedDescription)", isError: true)
            }
        }
        .fileImporter(
            isPresented: $isShowingImporter,
            allowedContentTypes: [.json, .commaSeparatedText, .plainText],
            allowsMultipleSelection: false
        ) { result in
            handleFileImport(result)
        }
    }

    private var autoBackupCaption: String {
        let schedule = "Автокопія зберігається локально на пристрої раз на 7 днів (ротація останніх \(AutoBackupService.defaultMaxFiles) копій)."
        guard let lastAutoBackupDate else {
            return "\(schedule) Ще не створювалась."
        }
        let dateText = lastAutoBackupDate.formatted(date: .abbreviated, time: .shortened)
        return "\(schedule) Остання: \(dateText)."
    }

    private func showStatus(_ message: String, isError: Bool) {
        statusMessage = message
        isErrorStatus = isError
    }

    private func refreshAutoBackupState() {
        lastAutoBackupDate = AutoBackupService.lastBackupDate()
        if let directory = try? AutoBackupService.defaultBackupsDirectory() {
            latestAutoBackupURL = AutoBackupService.existingBackups(in: directory).first
        } else {
            latestAutoBackupURL = nil
        }
    }

    private func refreshShareFile() {
        preparedShareURL = try? LocalBackupService.writeTemporaryExportFile(
            format: .json,
            from: modelContext
        )
    }

    private func startFileExport(_ format: BackupExportFormat) {
        do {
            let data = try LocalBackupService.exportData(format: format, from: modelContext)
            exportFormat = format
            exportDocument = BackupExportDocument(data: data)
            exportFilename = LocalBackupService.defaultFilename(for: format)
            isShowingExporter = true
        } catch {
            showStatus("Не вдалося підготувати резервну копію: \(error.localizedDescription)", isError: true)
        }
    }

    private func createLocalBackupNow() {
        do {
            let url = try AutoBackupService.performBackup(in: modelContext)
            refreshAutoBackupState()
            showStatus("Локальну копію збережено: \(url.lastPathComponent)", isError: false)
        } catch {
            showStatus("Не вдалося створити локальну копію: \(error.localizedDescription)", isError: true)
        }
    }

    private func restoreFromAutoBackup(_ url: URL) {
        do {
            let data = try Data(contentsOf: url)
            let summary = try LocalBackupService.importData(data, into: modelContext)
            showStatus(summary.localizedSummary, isError: false)
            refreshShareFile()
        } catch {
            showStatus("Не вдалося відновити дані з локальної автокопії.", isError: true)
        }
    }

    private func handleFileImport(_ result: Result<[URL], any Error>) {
        switch result {
        case .failure(let error):
            showStatus("Не вдалося відкрити файл: \(error.localizedDescription)", isError: true)

        case .success(let urls):
            guard let url = urls.first else { return }
            let hasSecurityAccess = url.startAccessingSecurityScopedResource()
            defer {
                if hasSecurityAccess {
                    url.stopAccessingSecurityScopedResource()
                }
            }

            do {
                let data = try Data(contentsOf: url)
                let summary = try LocalBackupService.importData(data, into: modelContext)
                showStatus(summary.localizedSummary, isError: false)
                refreshShareFile()
            } catch {
                showStatus("Файл пошкоджений або має непідтримуваний формат резервної копії.", isError: true)
            }
        }
    }
}
