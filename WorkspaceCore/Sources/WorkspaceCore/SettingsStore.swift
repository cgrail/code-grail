import Foundation

/// Loads and saves `AppSettings` as a JSON file.
public struct SettingsStore: Sendable {
    public let fileURL: URL

    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    /// The default location: `~/Library/Application Support/CodeGrail/settings.json`.
    public static func standard() -> SettingsStore {
        SettingsStore(fileURL: AppFolders.applicationSupport.appendingPathComponent("settings.json"))
    }

    /// Returns the defaults when the file is missing or cannot be read.
    public func load() -> AppSettings {
        guard let data = try? Data(contentsOf: fileURL),
              let settings = try? JSONDecoder().decode(AppSettings.self, from: data) else {
            return .defaults
        }
        return settings
    }

    public func save(_ settings: AppSettings) throws {
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(settings).write(to: fileURL, options: .atomic)
    }
}
