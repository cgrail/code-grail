import Foundation

/// A folder that the app can open in an editor: the main checkout of a project or one of its worktrees.
public struct EditorTarget: Hashable, Identifiable, Sendable {
    public enum Kind: Hashable, Sendable {
        case mainCheckout
        case worktree
    }

    public var id: String { path }
    /// Absolute path of the folder that the editor opens.
    public let path: String
    /// Folder name, for example `project1-main`.
    public let name: String
    /// Branch name without `refs/heads/`, or `nil` when the HEAD is detached.
    public let branch: String?
    public let kind: Kind
    /// Absolute path of the main checkout that owns the git data.
    public let projectPath: String

    public init(path: String, name: String, branch: String?, kind: Kind, projectPath: String) {
        self.path = path
        self.name = name
        self.branch = branch
        self.kind = kind
        self.projectPath = projectPath
    }

    /// Absolute path of the `.git` folder of the project.
    public var gitDirectoryPath: String { projectPath + "/.git" }
}

/// A project folder in the workspace root with its own `.git` folder.
public struct Project: Hashable, Identifiable, Sendable {
    public var id: String { path }
    public let name: String
    public let path: String
    public let mainCheckout: EditorTarget
    /// Linked worktrees, sorted by name. The main checkout is not in this list.
    public let worktrees: [EditorTarget]

    public init(name: String, path: String, mainCheckout: EditorTarget, worktrees: [EditorTarget]) {
        self.name = name
        self.path = path
        self.mainCheckout = mainCheckout
        self.worktrees = worktrees
    }
}

/// The result of one scan of the workspace root.
public struct WorkspaceSnapshot: Equatable, Sendable {
    public let rootPath: String
    public let projects: [Project]

    public init(rootPath: String, projects: [Project]) {
        self.rootPath = rootPath
        self.projects = projects
    }

    /// Folder that holds all linked worktrees, for example `<root>/worktrees`.
    public var worktreesPath: String { rootPath + "/" + WorkspaceLayout.worktreesFolderName }

    /// The sidebar selection of a project. The main checkout has the same path, so the project gets a prefix.
    public static func selection(ofProject path: String) -> String { "project:" + path }

    /// The project of a sidebar selection from `selection(ofProject:)`, else `nil`.
    public func project(forSelection selection: String) -> Project? {
        guard selection.hasPrefix("project:") else { return nil }
        let path = String(selection.dropFirst("project:".count))
        return projects.first { $0.path == path }
    }

    /// The window title and subtitle for a sidebar selection: the project, and the branch of a main checkout or worktree.
    public func windowTitle(forSelection selection: String?) -> (title: String, subtitle: String) {
        if let selection, let project = project(forSelection: selection) { return (project.name, "") }
        if let selection, let target = target(withPath: selection) {
            let project = projects.first { $0.path == target.projectPath }
            return (project?.name ?? target.name, target.branch ?? "detached HEAD")
        }
        return ("Code Grail", "")
    }

    public func target(withPath path: String) -> EditorTarget? {
        for project in projects {
            if project.mainCheckout.path == path { return project.mainCheckout }
            if let match = project.worktrees.first(where: { $0.path == path }) { return match }
        }
        return nil
    }
}

public enum WorkspaceLayout {
    /// Name of the folder in the workspace root that holds the worktrees of all projects.
    public static let worktreesFolderName = "worktrees"
}
