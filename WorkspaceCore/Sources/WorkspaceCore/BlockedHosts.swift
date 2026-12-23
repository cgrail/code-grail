import Foundation

/// The hosts that the firewall blocked and that the app offers to allow while the user looks at the terminal.
public enum BlockedHosts {
    /// The hosts of `blocked` to offer: without the allowed hosts and `dismissed`, without usage data that no program needs,
    /// and without text that is not a host name, because a container can write any text to its log.
    public static func offered(_ blocked: [String], allowed: [String], dismissed: Set<String>) -> [String] {
        let known = dismissed.union(allowed.map { $0.lowercased() })
        var seen: Set<String> = []
        return blocked.map { $0.lowercased() }.filter {
            isHostName($0) && !known.contains($0) && !KnownHosts.isUsageData($0) && seen.insert($0).inserted
        }
    }

    /// `true` for an exact host name or an IPv4 address. It cannot start with `-` or `@`, which `dig` reads as an option.
    static func isHostName(_ text: String) -> Bool {
        text.wholeMatch(of: #/[A-Za-z0-9_][A-Za-z0-9._\-]{0,252}/#) != nil
    }

    /// Lets the running firewall reach the host `$1`, like `add_host` of `init-firewall.sh`. Runs as root: `dev` cannot change the firewall.
    /// The DNS cache reads its file again on SIGHUP. It runs as `nobody`, and root of the container has no right to signal other users.
    static let allowScript = """
        PATH=/usr/sbin:/usr/bin:/sbin:/bin
        ip='^[0-9]+(\\.[0-9]+){3}$'
        if echo "$1" | grep -qE "$ip"; then ips="$1"; else ips="$(dig -r +short A "$1" | grep -E "$ip")"; fi
        [ -n "$ips" ] || exit 1
        for address in $ips; do
          ipset add -exist allowed-hosts "$address" || exit 1
          [ "$address" = "$1" ] || echo "$address $1" >> /run/allowed-hosts
        done
        setpriv --reuid=nobody --clear-groups pkill -HUP dnsmasq || true
        """
}

extension ContainerManager {
    /// Allows `host` in the firewall of the running container, without a restart. `false` when the firewall did not change.
    public func allow(host: String, containerName: String) async -> Bool {
        guard BlockedHosts.isHostName(host) else { return false }
        let result = try? await runner.run(Self.tool, ["exec", "--user", "root", containerName, "/bin/sh", "-c", BlockedHosts.allowScript, "sh", host])
        return result?.succeeded == true
    }
}
