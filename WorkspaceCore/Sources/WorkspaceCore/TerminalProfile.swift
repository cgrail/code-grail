import Foundation

/// The shell that a terminal pane runs: fish in the container, zsh in the VM, or a shell on the Mac, also in its sandbox.
public enum TerminalProfile: Hashable, Sendable {
    case container
    case vm
    case mac(shell: String)
    case macSandbox(shell: String)

    private static let macSandboxID = "mac-sandbox:"

    /// The value in `AppSettings.defaultTerminal`: `container` or the path of the shell on the Mac.
    public var id: String {
        switch self {
        case .container: "container"
        case .vm: "vm"
        case .mac(let shell): shell
        case .macSandbox(let shell): Self.macSandboxID + shell
        }
    }

    public init(id: String) {
        self = id == "container" ? .container : id == "vm" ? .vm
            : id.hasPrefix(Self.macSandboxID) ? .macSandbox(shell: String(id.dropFirst(Self.macSandboxID.count))) : .mac(shell: id)
    }

    /// For example `fish · Container` or `zsh · Mac`.
    public var title: String {
        switch self {
        case .container: "fish · Container"
        case .vm: "zsh · VM"
        case .mac(let shell): (shell as NSString).lastPathComponent + " · Mac"
        case .macSandbox(let shell): (shell as NSString).lastPathComponent + " · Mac Sandbox"
        }
    }

    public var isContainer: Bool { self == .container }

    /// `true` for the container, the VM and the Mac sandbox: the shells that end when the editor of the folder stops.
    public var isSandbox: Bool {
        if case .mac = self { false } else { true }
    }

    /// `true` when the button of `command` runs it with Return: always in a sandbox. In a shell on the Mac,
    /// only a command of the project files in `groups`, because each program in a terminal can make up a command
    /// (`TerminalCommand.mark`), and only if the folder runs on the Mac: else a container can write the project files.
    public func runs(_ command: FolderCommand, runtime: FolderRuntime, groups: [ProjectActionGroup]) -> Bool {
        isSandbox || (runtime == .mac && groups.contains { ($0.main + $0.others).contains { $0.line == command.line } })
    }

    /// The sandbox shell of a folder of `runtime`: the container, the VM, or the first shell on the Mac, for a Mac sandbox in it.
    public static func sandbox(_ runtime: FolderRuntime, macShells: [String]) -> TerminalProfile {
        switch runtime {
        case .container: .container
        case .vm: .vm
        case .mac: .mac(shell: macShells.first ?? "/bin/zsh")
        case .macSandbox: .macSandbox(shell: macShells.first ?? "/bin/zsh")
        }
    }

    /// The profile for a folder of `runtime`: a sandbox shell becomes the one of the folder.
    public func on(_ runtime: FolderRuntime, macShells: [String]) -> TerminalProfile {
        isSandbox ? Self.sandbox(runtime, macShells: macShells) : self
    }

    /// The sandbox of the folder and the shells on the Mac, for the menu of the terminal. A folder on the Mac has only the shells on the Mac.
    public static func all(macShells: [String], runtime: FolderRuntime = .container) -> [TerminalProfile] {
        (runtime == .mac ? [] : [sandbox(runtime, macShells: macShells)]) + macShells.map { .mac(shell: $0) }
    }

    /// The shell on the Mac for the Mac button: the default terminal if it is on the Mac, else the first shell.
    public static func mac(default id: String, macShells: [String]) -> TerminalProfile? {
        let saved = saved(id, macShells: macShells)
        return saved.isContainer ? macShells.first.map { .mac(shell: $0) } : saved
    }

    /// The profile of `id`. If its shell is not on the Mac any more, the container.
    public static func saved(_ id: String, macShells: [String]) -> TerminalProfile {
        let profile = TerminalProfile(id: id)
        return all(macShells: macShells).contains(profile) ? profile : .container
    }
}

/// The shells on the Mac that a terminal can run.
public enum MacShells {
    static let candidates = ["/opt/homebrew/bin/fish", "/usr/local/bin/fish", "/bin/zsh", "/bin/bash"]

    /// The installed shells: fish first, then the login shell, then the others. One path for each name.
    public static func available(loginShell: String,
                                 isInstalled: (String) -> Bool = FileManager.default.isExecutableFile) -> [String] {
        let fish = candidates.filter { $0.hasSuffix("/fish") }
        var names: Set<String> = []
        return (fish + [loginShell] + candidates).filter { path in
            isInstalled(path) && names.insert((path as NSString).lastPathComponent).inserted
        }
    }
}
