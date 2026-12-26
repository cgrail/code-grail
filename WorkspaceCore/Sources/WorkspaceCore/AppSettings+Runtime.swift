import Foundation

/// Where VS Code and the terminal of a folder run.
public enum FolderRuntime: String, CaseIterable, Sendable {
    case mac, container, vm, macSandbox

    public var title: String {
        switch self {
        case .mac: "Mac"
        case .container: "Container"
        case .vm: "VM"
        case .macSandbox: "Mac Sandbox"
        }
    }

    /// The name in a sentence, like "Start the container".
    public var noun: String {
        switch self {
        case .mac: "Mac"
        case .container: "container"
        case .vm: "VM"
        case .macSandbox: "Mac sandbox"
        }
    }

    /// `true` when the programs run on macOS of the Mac itself: they use its tools, its memory and its network.
    public var isOnMac: Bool { self == .mac || self == .macSandbox }
}

extension AppSettings {
    /// The default runtime of the project, for the folders without their own.
    public func runtime(projectPath: String) -> FolderRuntime {
        if projectsWithoutContainer.contains(projectPath) { return .mac }
        if projectsInMacSandbox.contains(projectPath) { return .macSandbox }
        return projectsInVM.contains(projectPath) ? .vm : .container
    }

    public func runtime(_ target: EditorTarget) -> FolderRuntime {
        folderRuntime(path: target.path) ?? runtime(projectPath: target.projectPath)
    }

    /// The runtime that the folder selected in place of the runtime of its project, or `nil`.
    public func folderRuntime(path: String) -> FolderRuntime? {
        if pathsWithoutContainer.contains(path) { return .mac }
        if pathsInVM.contains(path) { return .vm }
        if pathsInMacSandbox.contains(path) { return .macSandbox }
        return pathsInContainer.contains(path) ? .container : nil
    }

    /// Selects the runtime of one folder. The runtime of its project removes the own selection of the folder.
    public mutating func setRuntime(_ runtime: FolderRuntime, for target: EditorTarget) {
        let own = runtime == self.runtime(projectPath: target.projectPath) ? nil : runtime
        Self.set(own == .mac, path: target.path, in: &pathsWithoutContainer)
        Self.set(own == .vm, path: target.path, in: &pathsInVM)
        Self.set(own == .macSandbox, path: target.path, in: &pathsInMacSandbox)
        Self.set(own == .container, path: target.path, in: &pathsInContainer)
    }

    /// `true` when the VMs of the project reach only the Mac and the hosts that the proxy of the app allows.
    /// Off by default: it needs **Limited** in **Network Access**.
    public func vmFirewall(projectPath: String) -> Bool {
        networkAccess(projectPath: projectPath, name: "").network == .allowedHosts && !projectsWithOpenVMNetwork.contains(projectPath)
    }

    /// On also selects **Limited**, because the firewall has no effect with **Full**.
    public mutating func setVMFirewall(_ on: Bool, projectPath: String) {
        Self.set(!on, path: projectPath, in: &projectsWithOpenVMNetwork)
        if on { setNetwork(.allowedHosts, projectPath: projectPath) }
    }

    /// The image of the VMs of the project.
    public func vmImage(projectPath: String) -> VMImage {
        vmImages[projectPath].map(VMImage.init(reference:)) ?? .standard
    }

    public mutating func setVMImage(_ image: VMImage, projectPath: String) {
        vmImages[projectPath] = image == .standard ? nil : image.reference
    }

    /// The Linux system of the containers of the project. An unknown one of a newer version gives the standard.
    public func linuxSystem(projectPath: String) -> LinuxSystem {
        linuxSystems[projectPath].flatMap(LinuxSystem.init) ?? .standard
    }

    public mutating func setLinuxSystem(_ system: LinuxSystem, projectPath: String) {
        linuxSystems[projectPath] = system == .standard ? nil : system.rawValue
    }

    /// Selects the default runtime of the new worktrees of `project`. Its folders of now stay where they are.
    public mutating func setDefaultRuntime(_ runtime: FolderRuntime, for project: Project) {
        let folders = ([project.mainCheckout] + project.worktrees).map { ($0, self.runtime($0)) }
        setRuntime(runtime, projectPath: project.path)
        for (folder, used) in folders { setRuntime(used, for: folder) }
    }

    public mutating func setRuntime(_ runtime: FolderRuntime, projectPath: String) {
        Self.set(runtime == .mac, path: projectPath, in: &projectsWithoutContainer)
        Self.set(runtime == .vm, path: projectPath, in: &projectsInVM)
        Self.set(runtime == .macSandbox, path: projectPath, in: &projectsInMacSandbox)
    }
}
