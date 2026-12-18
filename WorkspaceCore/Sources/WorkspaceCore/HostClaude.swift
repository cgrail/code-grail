import Foundation

/// The Claude Code settings, skills and plugins of the Mac. Every container gets them read-only.
public struct HostClaude: Equatable, Sendable {
    /// The folder in the container with the copy of `settings.json`.
    public static let settingsTarget = "/data/host-claude"

    /// The Claude Code folder on the Mac, for example `~/.claude`.
    public let claudeDir: String
    /// The `skills` and `plugins` folders that exist on the Mac. They keep their Mac path in the
    /// container, because the plugin list of Claude Code has absolute paths.
    public let folders: [String]
    /// A folder with a copy of `settings.json`. A container can mount only folders, not files.
    public let settingsFolder: String

    /// Copies `settings.json` from `claudeDir` to `stagingDir`, or removes an old copy.
    public static func prepare(claudeDir: URL, stagingDir: URL) throws -> HostClaude {
        let fileManager = FileManager.default
        try fileManager.createDirectory(at: stagingDir, withIntermediateDirectories: true)
        let copy = stagingDir.appendingPathComponent("settings.json")
        if let data = try? Data(contentsOf: claudeDir.appendingPathComponent("settings.json")) {
            try data.write(to: copy, options: .atomic)
        } else {
            try? fileManager.removeItem(at: copy)
        }
        let folders = ["skills", "plugins"].map { claudeDir.appendingPathComponent($0).path }.filter {
            var isDirectory: ObjCBool = false
            return fileManager.fileExists(atPath: $0, isDirectory: &isDirectory) && isDirectory.boolValue
        }
        return HostClaude(claudeDir: claudeDir.path, folders: folders, settingsFolder: stagingDir.path)
    }

    /// Read-only mounts and the variable that tells the entrypoint where the folders are.
    var runArguments: [String] {
        var args: [String] = []
        for path in folders {
            args += ["--mount", "type=bind,source=\(path),target=\(path),readonly"]
        }
        args += ["--mount", "type=bind,source=\(settingsFolder),target=\(Self.settingsTarget),readonly",
                 "--env", "WW_HOST_CLAUDE=\(claudeDir)"]
        return args
    }
}
