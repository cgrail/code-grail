import Foundation

/// A named set of network rules for the containers of a project, like `Python` with `pypi.org`.
/// The coding keys are part of the stored settings: do not rename them.
public struct ContainerEnvironment: Codable, Equatable, Hashable, Identifiable, Sendable {
    public enum Network: String, Codable, CaseIterable, Sendable {
        /// The firewall allows the hosts of the settings and of the environment.
        case allowedHosts
        /// No firewall: the container can reach all hosts.
        case full

        public var title: String {
            switch self {
            case .allowedHosts: return "Limited"
            case .full: return "Full"
            }
        }

        /// What the selection means, for **Network Access** and **Clone from GitHub**.
        public var detail: String {
            switch self {
            case .allowedHosts:
                return "For people who know which hosts the project needs. The firewall blocks all other hosts, so installs, builds and tools can fail until you allow their hosts."
            case .full:
                return "The containers and VMs of the project can reach any host. The firewall is off, and the network log stays empty."
            }
        }
    }

    public var id: UUID
    public var name: String
    public var network: Network
    /// Hosts that the firewall allows in addition to the hosts of the settings.
    public var hosts: [String]
    /// `true` allows the hosts of `packageManagerHosts` too. A new environment allows them.
    public var packageManagers: Bool

    public init(id: UUID = UUID(), name: String, network: Network = .allowedHosts, hosts: [String] = [],
                packageManagers: Bool = true) {
        self.id = id
        self.name = name
        self.network = network
        self.hosts = hosts
        self.packageManagers = packageManagers
    }

    /// An environment from older versions has no `packageManagers`: it stays off.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        network = try container.decode(Network.self, forKey: .network)
        hosts = try container.decode([String].self, forKey: .hosts)
        packageManagers = try container.decodeIfPresent(Bool.self, forKey: .packageManagers) ?? false
    }

    /// The hosts of a text, separated by commas, spaces or lines, for example `pypi.org, crates.io`.
    public static func hosts(in text: String) -> [String] {
        text.split(whereSeparator: { $0 == "," || $0.isWhitespace }).map(String.init)
    }

    /// The registries of the common package managers, for **Allow package managers**.
    public static let packageManagerHosts = [
        // npm and Yarn
        "registry.npmjs.org", "registry.yarnpkg.com",
        // pip
        "pypi.org", "files.pythonhosted.org",
        // Cargo
        "crates.io", "index.crates.io", "static.crates.io",
        // Go
        "proxy.golang.org", "sum.golang.org",
        // RubyGems
        "rubygems.org", "index.rubygems.org",
        // Maven and Gradle
        "repo.maven.apache.org", "repo1.maven.org", "plugins.gradle.org", "services.gradle.org",
        // Swift Package Manager and CocoaPods
        "github.com", "codeload.github.com", "objects.githubusercontent.com", "cdn.cocoapods.org",
        // Homebrew
        "formulae.brew.sh", "ghcr.io", "pkg-containers.githubusercontent.com",
    ]
}

extension AppSettings {
    /// The environment of the project, or `nil` for **Default**: all hosts.
    public func environment(projectPath: String) -> ContainerEnvironment? {
        environmentIDs[projectPath].flatMap { id in environments.first { $0.id == id } }
    }

    public mutating func setEnvironment(_ id: UUID?, projectPath: String) {
        environmentIDs[projectPath] = id
    }

    /// The settings that a container of the project starts with: the environment adds its hosts,
    /// or turns the firewall off for **Full**.
    public func containerSettings(projectPath: String) -> AppSettings {
        var settings = self
        settings.memoryGB = memoryGB(projectPath: projectPath)
        let environment = networkAccess(projectPath: projectPath, name: "")
        switch environment.network {
        case .full: settings.firewallEnabled = false
        case .allowedHosts:
            let hosts = environment.hosts + (environment.packageManagers ? ContainerEnvironment.packageManagerHosts : [])
            for host in hosts where !settings.extraAllowedHosts.contains(host) {
                settings.extraAllowedHosts.append(host)
            }
        }
        return settings
    }

    /// The network access of the project: its environment, or a new one with `name`.
    /// The new one allows all hosts, because **Limited** must be a decision of the user.
    public func networkAccess(projectPath: String, name: String) -> ContainerEnvironment {
        environment(projectPath: projectPath) ?? ContainerEnvironment(name: name, network: .full)
    }

    /// Selects **Limited** or **Full** and keeps the hosts of the project.
    public mutating func setNetwork(_ network: ContainerEnvironment.Network, projectPath: String) {
        var access = networkAccess(projectPath: projectPath, name: (projectPath as NSString).lastPathComponent)
        guard access.network != network else { return }
        access.network = network
        setNetworkAccess(access, projectPath: projectPath)
    }

    /// Saves the network access of the project. An environment that other projects use too gets a copy,
    /// so that the change applies only to this project.
    public mutating func setNetworkAccess(_ access: ContainerEnvironment, projectPath: String) {
        var access = access
        if environmentIDs.contains(where: { $0.key != projectPath && $0.value == access.id }) {
            access.id = UUID()
        }
        if let index = environments.firstIndex(where: { $0.id == access.id }) {
            environments[index] = access
        } else {
            environments.append(access)
        }
        environmentIDs[projectPath] = access.id
    }
}
