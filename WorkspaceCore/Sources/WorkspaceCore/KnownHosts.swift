import Foundation

/// What the hosts in the network log are, and if the container needs them.
public enum KnownHosts {
    /// A domain matches itself and all its subdomains. The first match wins, so specific domains come first.
    static let all: [(domain: String, about: String)] = [
        ("statsig.anthropic.com", "Claude Code: feature flags and usage data. Claude Code works without it."),
        ("anthropic.com", "Claude Code: the Claude service. Claude Code needs it."),
        ("claude.ai", "Claude Code: the sign-in with a Claude account. Claude Code needs it."),
        ("claude.com", "Claude Code: the sign-in with a Claude account. Claude Code needs it."),
        ("sentry.io", "Error reports, for example of Claude Code. Not needed."),
        ("statsig.com", "Feature flags and usage data, for example of Claude Code. Not needed."),
        ("datadoghq.com", "Logs and usage data, for example of Claude Code. Not needed."),
        ("events.data.microsoft.com", "VS Code usage data (telemetry). Not needed. Blocking it is fine."),
        ("dc.services.visualstudio.com", "VS Code usage data (telemetry). Not needed. Blocking it is fine."),
        ("applicationinsights.azure.com", "Usage data of VS Code or an extension. Not needed. Blocking it is fine."),
        ("update.code.visualstudio.com", "VS Code: the server download and the update check. VS Code needs it."),
        ("vscode-cdn.net", "VS Code: the server download and its files. VS Code needs it."),
        ("download.prss.microsoft.com", "VS Code: the server download. VS Code needs it."),
        ("vscode.blob.core.windows.net", "VS Code: the server download. VS Code needs it."),
        ("vscode-unpkg.net", "VS Code: the web part of extensions. Only some extensions need it."),
        ("marketplace.visualstudio.com", "VS Code: the extension store. Needed to install and update extensions."),
        ("vsassets.io", "VS Code: extension downloads from the extension store."),
        ("vscode-sync.trafficmanager.net", "VS Code: Settings Sync. Not needed in the container."),
        ("login.microsoftonline.com", "Microsoft sign-in, for example for Settings Sync. Not needed in the container."),
        ("login.live.com", "Microsoft sign-in, for example for Settings Sync. Not needed in the container."),
        ("open-vsx.org", "A second extension store. Some extensions use it."),
        ("githubcopilot.com", "GitHub Copilot. Only needed if you use Copilot."),
        ("githubusercontent.com", "Files from GitHub, for example downloads and pictures."),
        ("github.com", "GitHub: git fetch and push, and the GitHub API. git needs it."),
        ("npmjs.org", "npm packages. Needed for `npm install`."),
        ("yarnpkg.com", "Yarn packages. Needed for `yarn install`."),
        ("pypi.org", "Python packages. Needed for `pip install`."),
        ("pythonhosted.org", "Python package downloads. Needed for `pip install`."),
        ("debian.org", "Debian packages. Needed for `apt-get install`."),
    ]

    /// The hosts of `all` that only get usage data and error reports, or that VS Code asks by itself.
    static let usageData = ["statsig.anthropic.com", "sentry.io", "statsig.com", "datadoghq.com", "events.data.microsoft.com",
                            "dc.services.visualstudio.com", "applicationinsights.azure.com", "vscode-sync.trafficmanager.net",
                            "exp.enterprise.githubcopilot.com", "exp.individual.githubcopilot.com"]

    /// `true` for a host that no command of the user needs.
    static func isUsageData(_ host: String) -> Bool {
        usageData.contains { host == $0 || host.hasSuffix("." + $0) }
    }

    /// What `host` is, or `nil` for a host that this list does not know.
    public static func about(_ host: String) -> String? {
        all.first { host == $0.domain || host.hasSuffix("." + $0.domain) }?.about
    }
}
