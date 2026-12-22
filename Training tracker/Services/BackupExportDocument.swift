import Foundation
import SwiftUI
import UniformTypeIdentifiers

nonisolated struct BackupExportDocument: FileDocument, Sendable {
    static var readableContentTypes: [UTType] {
        [.json, .commaSeparatedText, .plainText]
    }

    let data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        self.data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
