import Foundation
import SwiftData

/// Періодичне автоматичне локальне резервне копіювання (суто офлайн).
///
/// Копії у форматі JSON зберігаються в `Documents/Backups` (доступно у «Файли → На iPhone → Training tracker»),
/// створюються не частіше ніж раз на `defaultInterval` під час запуску додатку та ротуються,
/// залишаючи лише `defaultMaxFiles` найновіших файлів.
@MainActor
enum AutoBackupService {
    nonisolated static let lastBackupDefaultsKey = "autoBackup.lastBackupDate"
    nonisolated static let defaultInterval: TimeInterval = 7 * 24 * 60 * 60
    nonisolated static let defaultMaxFiles = 5
    nonisolated static let filenamePrefix = "TrainingTracker-AutoBackup-"
    nonisolated static let directoryName = "Backups"

    static func defaultBackupsDirectory(fileManager: FileManager = .default) throws -> URL {
        let documents = try fileManager.url(
            for: .documentDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        return documents.appendingPathComponent(directoryName, isDirectory: true)
    }

    static func lastBackupDate(defaults: UserDefaults = .standard) -> Date? {
        defaults.object(forKey: lastBackupDefaultsKey) as? Date
    }

    static func isBackupDue(
        now: Date = Date(),
        defaults: UserDefaults = .standard,
        interval: TimeInterval = AutoBackupService.defaultInterval
    ) -> Bool {
        guard let lastDate = lastBackupDate(defaults: defaults) else { return true }
        // Якщо системний час переведено назад, вважаємо копію простроченою.
        if lastDate > now { return true }
        return now.timeIntervalSince(lastDate) >= interval
    }

    static func filename(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        return "\(filenamePrefix)\(formatter.string(from: date)).json"
    }

    /// Створює копію, лише якщо з моменту попередньої минуло щонайменше `interval`.
    @discardableResult
    static func performBackupIfNeeded(
        in context: ModelContext,
        now: Date = Date(),
        defaults: UserDefaults = .standard,
        directory: URL? = nil,
        interval: TimeInterval = AutoBackupService.defaultInterval,
        maxFiles: Int = AutoBackupService.defaultMaxFiles
    ) -> URL? {
        guard isBackupDue(now: now, defaults: defaults, interval: interval) else { return nil }
        return try? performBackup(
            in: context,
            now: now,
            defaults: defaults,
            directory: directory,
            maxFiles: maxFiles
        )
    }

    /// Примусово створює локальну JSON-копію та ротує старі файли.
    @discardableResult
    static func performBackup(
        in context: ModelContext,
        now: Date = Date(),
        defaults: UserDefaults = .standard,
        directory: URL? = nil,
        maxFiles: Int = AutoBackupService.defaultMaxFiles
    ) throws -> URL {
        let fileManager = FileManager.default
        let targetDirectory = try directory ?? defaultBackupsDirectory(fileManager: fileManager)
        try fileManager.createDirectory(at: targetDirectory, withIntermediateDirectories: true)

        let data = try LocalBackupService.exportData(format: .json, from: context, exportedAt: now)
        let fileURL = targetDirectory.appendingPathComponent(filename(for: now))
        try data.write(to: fileURL, options: .atomic)

        defaults.set(now, forKey: lastBackupDefaultsKey)
        rotateBackups(in: targetDirectory, keeping: maxFiles)
        return fileURL
    }

    /// Автокопії в каталозі, від найновішої до найстарішої.
    static func existingBackups(in directory: URL) -> [URL] {
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }
        return urls
            .filter { $0.lastPathComponent.hasPrefix(filenamePrefix) && $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
    }

    static func rotateBackups(in directory: URL, keeping maxFiles: Int) {
        let limit = max(1, maxFiles)
        let backups = existingBackups(in: directory)
        guard backups.count > limit else { return }
        for url in backups.dropFirst(limit) {
            try? FileManager.default.removeItem(at: url)
        }
    }
}
