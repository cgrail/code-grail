import Foundation

/// Arguments for git commands that the app runs on the Mac.
/// The containers can write the `.git` folder of a project, so its hooks and its file monitor
/// must not run on the Mac.
public enum HostGit {
    public static let safeOptions = ["-c", "core.hooksPath=/dev/null", "-c", "core.fsmonitor=false"]

    /// Arguments that run `command` in the folder `path` with the safe options.
    public static func arguments(in path: String, _ command: [String]) -> [String] {
        ["-C", path] + safeOptions + command
    }
}
