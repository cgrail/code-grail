import Foundation

/// The folders of the app on the Mac. Up to version 0.3 the app was named Worktree Workspace.
public enum AppFolders {
    public static let name = "CodeGrail"
    static let oldName = "WorktreeWorkspace"
    public static let bundleID = "de.grails.CodeGrail"
    static let oldBundleID = "de.grails.WorktreeWorkspace"

    /// `~/Library/Application Support/CodeGrail`.
    public static var applicationSupport: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent(name)
    }

    /// Moves the data of the old app name to the new one: the settings, the shared folders and the
    /// storage of the web views with the VS Code settings. Nothing moves when the new folder exists.
    public static func moveOldData(library: URL = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0],
                                   fileManager: FileManager = .default) {
        let pairs = [("Application Support/" + oldName, "Application Support/" + name),
                     ("WebKit/" + oldBundleID, "WebKit/" + bundleID)]
        for (old, new) in pairs {
            let from = library.appendingPathComponent(old)
            let to = library.appendingPathComponent(new)
            guard fileManager.fileExists(atPath: from.path), !fileManager.fileExists(atPath: to.path) else { continue }
            try? fileManager.createDirectory(at: to.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? fileManager.moveItem(at: from, to: to)
        }
    }
}
