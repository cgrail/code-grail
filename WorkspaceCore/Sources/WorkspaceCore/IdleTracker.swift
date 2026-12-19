import Foundation

/// Remembers when each editor was last selected, to find editors that the app can stop.
/// The selected editor is in use, so it is never idle.
public struct IdleTracker: Equatable, Sendable {
    private var lastUsed: [String: Date] = [:]
    /// Editors that were reloaded after their last use. They reload again only after the next use.
    private var reloaded: Set<String> = []

    public init() {}

    /// Records that the editor of `path` was in use at `date`. A `nil` path does nothing.
    public mutating func markUsed(_ path: String?, at date: Date) {
        guard let path else { return }
        lastUsed[path] = date
        reloaded.remove(path)
    }

    /// Forgets the editor of `path`, for example after the app stopped it.
    public mutating func forget(_ path: String) {
        lastUsed[path] = nil
        reloaded.remove(path)
    }

    /// Paths of the editors that were hidden for `minutes` and were not reloaded since their last use.
    /// A reload gives the editor the newest VS Code server and the updated extensions.
    public mutating func pathsToReload(at now: Date, minutes: Int, selectedPath: String?) -> [String] {
        let paths = idlePaths(at: now, minutes: minutes, selectedPath: selectedPath).filter { !reloaded.contains($0) }
        reloaded.formUnion(paths)
        return paths
    }

    /// Paths of the editors that were not in use for `minutes` or more, sorted.
    /// - Parameters:
    ///   - minutes: 0 or less turns the idle stop off and gives no paths.
    ///   - selectedPath: the editor that is in use now.
    public func idlePaths(at now: Date, minutes: Int, selectedPath: String?) -> [String] {
        guard minutes > 0 else { return [] }
        let limit = TimeInterval(minutes * 60)
        return lastUsed
            .filter { path, date in path != selectedPath && now.timeIntervalSince(date) >= limit }
            .map(\.key)
            .sorted()
    }
}
