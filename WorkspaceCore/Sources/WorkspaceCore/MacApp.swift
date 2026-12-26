import Foundation

/// The apps on the Mac that **Open on the Mac** offers for a folder.
public enum MacApp: CaseIterable, Sendable {
    case xcode, vsCode, intelliJ, kiri, ghostty, terminal

    public var title: String {
        switch self {
        case .xcode: "Xcode"
        case .vsCode: "VS Code"
        case .intelliJ: "IntelliJ IDEA"
        case .kiri: "Kiri"
        case .ghostty: "Ghostty"
        case .terminal: "Terminal"
        }
    }

    /// The first installed one opens the folder. IntelliJ IDEA also has a Community Edition with its own ID.
    public var bundleIDs: [String] {
        switch self {
        case .xcode: ["com.apple.dt.Xcode"]
        case .vsCode: [LocalEditor.bundleID]
        case .intelliJ: ["com.jetbrains.intellij", "com.jetbrains.intellij.ce"]
        case .kiri: ["se.hellsoft.kiri"]
        case .ghostty: ["com.mitchellh.ghostty"]
        case .terminal: ["com.apple.Terminal"]
        }
    }

    /// The installed apps for the folder in `path`: Xcode only with an Xcode project, and Terminal only without Ghostty.
    public static func available(for path: String, isInstalled: (MacApp) -> Bool) -> [MacApp] {
        let installed = allCases.filter(isInstalled)
        return installed.filter { app in
            switch app {
            case .xcode: ProjectActions.xcodeFile(in: path) != nil
            case .vsCode, .intelliJ, .kiri, .ghostty: true
            case .terminal: !installed.contains(.ghostty)
            }
        }
    }

    /// What the app opens for the folder in `path`. Terminal needs a file with `terminalScript` instead.
    public func url(for path: String) -> URL {
        let folder = URL(fileURLWithPath: path, isDirectory: true)
        guard self == .xcode, let file = ProjectActions.xcodeFile(in: path) else { return folder }
        return folder.appendingPathComponent(file)
    }

    /// A `.command` file for Terminal, which has no option for the shell. The script deletes its own file.
    public static func terminalScript(path: String, shell: String) -> String {
        """
        #!/bin/sh
        rm -f -- "$0"
        cd -- \(TerminalCommand.quoted(path)) || exit
        exec \(TerminalCommand.quoted(shell)) -l

        """
    }
}
