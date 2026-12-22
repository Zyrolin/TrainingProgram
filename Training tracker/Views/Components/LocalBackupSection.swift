import Foundation
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct LocalBackupSection: View {
    @Environment(\.modelContext) private var modelContext

    let dataSignature: String

    @State private var selectedFormat: BackupExportFormat = .json
    @State private var exportDocument: BackupExportDocument?
    @State private var exportFilename: String = ""
    @State private var isShowingExporter = false
    @State private var isShowingImporter = false

    @State private var preparedShareURL: URL?
    @State private var statusMessage: String?
    @State private var isErrorStatus = false

    var body: some View {
        Section("Резервне копіювання (офлайн)") {
            Picker("Формат експорту", selection: $selectedFormat) {
                ForEach(BackupExportFormat.allCases) { format in
                    Text(format.rawValue).tag(format)
                }
            }
            .pickerStyle(.segmented)

            Button {
                startFileExport()
            } label: {
                Label("Зберегти резервну копію у Файли (\(selectedFormat.rawValue))", systemImage: "square.and.arrow.down")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.borderedProminent)

            if let shareURL = preparedShareURL {
                ShareLink(item: shareURL) {
                    Label("Поділитися файлом (\(selectedFormat.rawValue))", systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.bordered)
            }

            Button {
                isShowingImporter = true
            } label: {
                Label("Імпортувати з файлу (JSON або CSV)", systemImage: "tray.and.arrow.down")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.bordered)

            if let statusMessage {
                Text(statusMessage)
                    .font(.caption)
                    .foregroundStyle(isErrorStatus ? .red : .green)
            }

            Text("Бекап містить профіль атлета, тренування, шаблони, власні вправи, стрибки та спринти. Зберігається локально без хмарних серверів.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .onAppear {
            refreshShareFile()
        }
        .onChange(of: selectedFormat) { _, _ in
            refreshShareFile()
        }
        .onChange(of: dataSignature) { _, _ in
            refreshShareFile()
        }
        .fileExporter(
            isPresented: $isShowingExporter,
            document: exportDocument,
            contentType: selectedFormat.contentType,
            defaultFilename: exportFilename
        ) { result in
            switch result {
            case .success:
                statusMessage = "Резервну копію (\(selectedFormat.rawValue)) збережено у Файли."
                isErrorStatus = false
            case .failure(let error):
                statusMessage = "Помилка збереження файлу: \(error.localizedDescription)"
                isErrorStatus = true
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

    private func refreshShareFile() {
        preparedShareURL = try? LocalBackupService.writeTemporaryExportFile(
            format: selectedFormat,
            from: modelContext
        )
    }

    private func startFileExport() {
        do {
            let data = try LocalBackupService.exportData(format: selectedFormat, from: modelContext)
            exportDocument = BackupExportDocument(data: data)
            exportFilename = LocalBackupService.defaultFilename(for: selectedFormat)
            isShowingExporter = true
        } catch {
            statusMessage = "Не вдалося підготувати резервну копію: \(error.localizedDescription)"
            isErrorStatus = true
        }
    }

    private func handleFileImport(_ result: Result<[URL], any Error>) {
        switch result {
        case .failure(let error):
            statusMessage = "Не вдалося відкрити файл: \(error.localizedDescription)"
            isErrorStatus = true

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
                statusMessage = summary.localizedSummary
                isErrorStatus = false
                refreshShareFile()
            } catch {
                statusMessage = "Файл пошкоджений або має непідтримуваний формат резервної копії."
                isErrorStatus = true
            }
        }
    }
}
