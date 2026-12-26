import CryptoKit
import Foundation

/// The **Mac Sandbox** of a folder: VS Code and the shells run on the Mac in a native sandbox (`sandbox-exec`).
/// Each folder has its own home folder, so the programs neither read nor change the files of the user.
/// The app never writes into `dataPath` after the start, because a program in the sandbox could put a link there.
public struct MacSandbox: Sendable {
    static let namePrefix = "mac-"
    /// `~/Library/Application Support/CodeGrail/mac-sandbox`.
    public static var standardRoot: String { AppFolders.applicationSupport.appendingPathComponent("mac-sandbox").path }
    /// Folders in the home folder with installed tools and without secrets. The programs can only read them.
    static let toolFolders = [".local/bin", ".local/share/claude", ".nvm", ".volta", ".bun", ".cargo/bin", ".rustup", ".pyenv",
                              ".sdkman", "go/bin", "Library/pnpm", "Applications"]

    public let target: EditorTarget
    let root: String
    let home: String
    let temporaryRoot: String

    /// - Parameter root: the folder with the data of all sandboxes. `home` is the home folder of the user.
    public init(target: EditorTarget, root: String = standardRoot, home: String = NSHomeDirectory(), temporaryRoot: String = "/private/tmp") {
        self.target = target
        self.root = root
        self.home = home
        self.temporaryRoot = temporaryRoot
    }

    /// The name of the session and the first path segment of the editor pages, for example `mac-project1-main-3f9a01`.
    public var name: String {
        Self.namePrefix + ContainerSpec.containerName(for: target).dropFirst(ContainerSpec.namePrefix.count)
    }

    public static func isSandbox(_ name: String) -> Bool { name.hasPrefix(namePrefix) }

    /// The home folder, the server data and the tokens of this folder.
    public var dataPath: String { root + "/" + name }
    /// VS Code and its extensions, for all sandboxes. No project has this name: names start with `mac-`.
    var sharedPath: String { root + "/shared" }
    /// The Claude Code folder of the containers, so one sign-in is enough for the containers and the sandboxes.
    var claudePath: String {
        SharedFolders(root: (root as NSString).deletingLastPathComponent + "/shared").path(of: SharedFolders.claude)
    }
    /// A short path, because the path of a socket has at most 103 bytes.
    var temporaryPath: String { temporaryRoot + "/code-grail-" + name.suffix(6) }
    public var workspaceStoragePath: String { dataPath + "/server/data/User/workspaceStorage" }
    private var settingsPath: String { dataPath + "/server/data/Machine/settings.json" }

    /// Makes the folders of the sandbox. Only the user can open them.
    public func prepare() throws {
        for path in [dataPath, sharedPath, temporaryPath] {
            try FileManager.default.createDirectory(atPath: path, withIntermediateDirectories: true)
            // This fails if another user of the Mac made the folder.
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: path)
        }
        // shortcut: a new folder stops the copy of the sign-in from the volume of version 0.2. Copy it here if people miss it.
        try FileManager.default.createDirectory(atPath: claudePath, withIntermediateDirectories: true)
    }

    /// Deletes the data of the sandbox. The folder of the project and the shared data stay.
    public func deleteData() throws {
        for path in [dataPath, temporaryPath] where FileManager.default.fileExists(atPath: path) {
            try FileManager.default.removeItem(atPath: path)
        }
    }

    // MARK: Commands

    /// `words` in the sandbox. The paths are parameters, so a path cannot change the rules.
    func command(_ words: [String]) -> [String] {
        let writable = Self.folders(target.mounts + [dataPath, sharedPath, claudePath, temporaryPath])
        let readable = Self.folders(Self.toolFolders.map { home + "/" + $0 } + ["skills", "plugins"].map { home + "/.claude/" + $0 }
            + ["shell", "claude-settings"].map { (root as NSString).deletingLastPathComponent + "/" + $0 })
        // The projects can be outside the home folder.
        let blocked = Self.folders([home, (target.projectPath as NSString).deletingLastPathComponent]).filter { $0 != "/" }
        let parents = Set(writable.flatMap(Self.parents)).sorted()
        let groups = [("BLOCKED", blocked), ("PARENT", parents), ("READ", readable), ("WRITE", writable)]
        let parameters = groups.flatMap { key, paths in paths.enumerated().flatMap { ["-D", "\(key)\($0.offset)=\($0.element)"] } }
        return ["/usr/bin/sandbox-exec", "-p", Self.profile(counts: Dictionary(uniqueKeysWithValues: groups.map { ($0.0, $0.1.count) }))]
            + parameters + words
    }

    /// The real paths of the folders that exist. A link is left out: a program in a sandbox could put it in the place of a folder.
    private static func folders(_ paths: [String]) -> [String] {
        paths.compactMap { path in
            guard (try? FileManager.default.attributesOfItem(atPath: path))?[.type] as? FileAttributeType == .typeDirectory,
                  let real = realpath(path, nil) else { return nil }
            defer { free(real) }
            return String(cString: real)
        }
    }

    private static func parents(of path: String) -> [String] {
        let parent = (path as NSString).deletingLastPathComponent
        return parent == "/" ? [] : parents(of: parent) + [parent]
    }

    /// Variables of all programs in the sandbox. They hold no secrets, because each program on the Mac can read them.
    func environment(shell: String) -> [String: String] {
        let bin = [".local/bin", ".volta/bin", ".bun/bin", ".cargo/bin", ".pyenv/shims", "go/bin", "Library/pnpm"].map { home + "/" + $0 }
        return ["HOME": dataPath + "/home", "USER": NSUserName(), "LOGNAME": NSUserName(), "SHELL": shell, "LANG": "en_US.UTF-8",
                "TMPDIR": temporaryPath, "PATH": ([dataPath + "/home/.local/bin"] + bin + [HostSearchPath.value]).joined(separator: ":"),
                "CLAUDE_CONFIG_DIR": claudePath, "CLAUDE_CODE_TMPDIR": temporaryPath, "DISABLE_AUTOUPDATER": "1",
                "VSCODE_CLI_DATA_DIR": sharedPath + "/cli", "RUSTUP_HOME": home + "/.rustup", "NVM_DIR": home + "/.nvm",
                "GIT_CONFIG_SYSTEM": dataPath + "/gitconfig"]
    }

    /// The login shell `shell` in the sandbox, as one line for `/bin/sh -c`. It gets no variables of the app.
    func shellLine(_ shell: String, start: [String]) -> String {
        let variables = environment(shell: shell).merging(["TERM": "xterm-256color", "COLORTERM": "truecolor", "TERM_PROGRAM": "ghostty",
                                                                 TerminalCommand.sandboxMark: "1"]) { $1 }
        return TerminalCommand.line(["/usr/bin/env", "-i"] + variables.map { "\($0.key)=\($0.value)" }.sorted()
            + command(["/usr/bin/env"] + start))
    }

    /// The arguments for `/usr/bin/env` that start the VS Code server. `cli` is `LocalEditor.cliPath`.
    public func serverArguments(cli: String, port: Int) -> [String] {
        command(["/bin/sh", "-c", Self.startScript, "sh", dataPath, sharedPath, home + "/.claude",
                 (root as NSString).deletingLastPathComponent + "/claude-settings/settings.json", claudePath, cli]
            + LocalEditor.serveArguments(port: port, tokenFile: dataPath + "/token", dataPath: dataPath + "/server", route: name))
    }

    /// The variables of the server. The start script moves the secrets into files in the sandbox.
    public func serverEnvironment(shell: String, token: String, gitToken: String?, identity: GitIdentity?,
                                  editorSettings: [String: Any]) -> [String: String] {
        let settings = EditorSettings.merged(old: Self.read(settingsPath), values: editorSettings)
        return environment(shell: shell).merging([
            "GRAIL_TOKEN": token, "GRAIL_GIT_TOKEN": gitToken ?? "", "GRAIL_GIT_CONFIG": gitConfig(identity: identity, pushes: gitToken != nil),
            // Empty when the file is not plain JSON. The file then stays as it is.
            "GRAIL_SETTINGS": settings.map { String(decoding: $0, as: UTF8.self) } ?? ""]) { $1 }
    }

    /// `true` when Claude Code has an account in the sandboxes and containers. They cannot read the sign-in of the Mac, which is in the Keychain.
    public var isClaudeSignedIn: Bool {
        if FileManager.default.fileExists(atPath: claudePath + "/.credentials.json") { return true }
        let state = Self.read(claudePath + "/.claude.json").map { String(decoding: $0, as: UTF8.self) }
        return ProjectFile.object(state)?["oauthAccount"] is [String: Any]
    }

    /// A file that a program in the sandbox can write. The program can change the folders too, so no part of the path may be a link.
    private static func read(_ path: String) -> Data? {
        let file = Darwin.open(path, O_RDONLY | O_NOFOLLOW_ANY | O_NONBLOCK)
        guard file >= 0 else { return nil }
        let handle = FileHandle(fileDescriptor: file, closeOnDealloc: true)
        var info = stat()
        guard fstat(file, &info) == 0, info.st_mode & S_IFMT == S_IFREG, info.st_size <= ProjectFile.maxBytes else { return nil }
        return try? handle.readToEnd()
    }

    /// The git settings of the sandbox: the author, and pushes to GitHub with the token of the GitHub CLI sign-in, like in a container.
    func gitConfig(identity: GitIdentity?, pushes: Bool) -> String {
        let quoted = { (text: String) in
            "\"" + text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
                .replacingOccurrences(of: "\n", with: " ") + "\""
        }
        var lines: [String] = []
        if let identity { lines += ["[user]", "name = " + quoted(identity.name), "email = " + quoted(identity.email)] }
        if pushes {
            let helper = "!f() { test \"$1\" = get && echo username=x-access-token && echo \"password=$(cat "
                + TerminalCommand.quoted(dataPath + "/git-token") + ")\"; }; f"
            lines += ["[url \"https://\(GitHubProjects.host)/\"]", "insteadOf = git@\(GitHubProjects.host):",
                      "insteadOf = ssh://git@\(GitHubProjects.host)/",
                      "[credential \"https://\(GitHubProjects.host)\"]", "helper = " + quoted(helper)]
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// The storage of the web view for the editor page `url`, or `nil` for a page outside a Mac sandbox. Each sandbox has its own:
    /// the pages of one address share their cookies, and the cookie of VS Code on the Mac opens a terminal without a sandbox.
    public static func storageID(for url: URL) -> UUID? {
        guard let name = url.pathComponents.dropFirst().first, isSandbox(name) else { return nil }
        return storageID(name: name)
    }

    public static func storageID(name: String) -> UUID {
        Array(SHA256.hash(data: Data(name.utf8)).prefix(16)).withUnsafeBytes { UUID(uuid: $0.loadUnaligned(as: uuid_t.self)) }
    }
}
