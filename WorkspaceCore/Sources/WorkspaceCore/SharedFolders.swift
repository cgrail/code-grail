import Foundation

/// Folders on the Mac that all containers share: the VS Code command-line tool with the VS Code server,
/// the editor extensions, and the Claude Code sign-in and history.
/// They are folders and not named volumes, because a named volume can be in only one running container.
public struct SharedFolders: Equatable, Sendable {
    public struct Folder: Equatable, Sendable {
        /// The folder name on the Mac.
        public let name: String
        /// The path in the container.
        public let target: String
        /// The named volume that app version 0.2 used. Its content moves to the folder one time.
        public let oldVolume: String
    }

    public static let all = [
        Folder(name: "vscode-cli", target: "/data/cli", oldVolume: "ww-vscode-cli"),
        Folder(name: "vscode-extensions", target: "/data/extensions", oldVolume: "ww-vscode-extensions"),
        Folder(name: "claude", target: "/data/claude", oldVolume: "ww-claude")
    ]

    /// `~/Library/Application Support/WorktreeWorkspace/shared`.
    public static let standard: SharedFolders = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return SharedFolders(root: base.appendingPathComponent("WorktreeWorkspace/shared").path)
    }()

    public let root: String

    public init(root: String) {
        self.root = root
    }

    public func path(of folder: Folder) -> String {
        root + "/" + folder.name
    }

    var runArguments: [String] {
        Self.all.flatMap { ["--volume", "\(path(of: $0)):\($0.target)"] }
    }
}
