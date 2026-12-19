import Foundation

/// A port of a server in the container that the Mac reaches on `127.0.0.1:<hostPort>`.
public struct PortForward: Equatable, Identifiable, Sendable {
    /// The port that the server in the container listens on, also when it listens only on localhost.
    public let containerPort: Int
    /// The port on the Mac. The same as `containerPort` when it is free.
    public let hostPort: Int
    /// A relay in the container listens on this port and forwards to `containerPort` on localhost.
    public let relayPort: Int

    public var id: Int { containerPort }
}

/// Plans the forwarded ports of a container from `devcontainer.json` and the settings.
public enum PortForwarding {
    /// The relay ports start here. Servers seldom use them.
    public static let firstRelayPort = 40000

    /// The `forwardPorts` of the dev container file in `folder`, then the ports of the settings, each once.
    public static func ports(in folder: String, settings: [Int], read: (String) -> String?) -> [Int] {
        let file = read(folder + "/.devcontainer/devcontainer.json") ?? read(folder + "/.devcontainer.json")
        var result: [Int] = []
        for port in (file.map(forwardPorts(inJSONC:)) ?? []) + settings where isValid(port) && !result.contains(port) {
            result.append(port)
        }
        return result
    }

    /// Gives each port a host port and a relay port.
    /// - Parameters:
    ///   - isFree: tells if a port on the Mac is free.
    ///   - freePort: a free port on the Mac, for a port that another program uses.
    public static func plan(ports: [Int], isFree: (Int) -> Bool, freePort: () -> Int?) -> [PortForward] {
        var used: Set<Int> = []
        return ports.enumerated().compactMap { index, port in
            guard let hostPort = (isFree(port) && !used.contains(port)) ? port : freePort() else { return nil }
            used.insert(hostPort)
            return PortForward(containerPort: port, hostPort: hostPort, relayPort: firstRelayPort + index)
        }
    }

    /// `forwardPorts` of a `devcontainer.json`: numbers, or strings such as `"3000"` and `"localhost:3000"`.
    /// Ports of other hosts, such as `"db:5432"`, are for other containers and stay out.
    static func forwardPorts(inJSONC text: String) -> [Int] {
        guard let data = jsonWithoutComments(text).data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let entries = object["forwardPorts"] as? [Any] else { return [] }
        return entries.compactMap { entry in
            if let port = entry as? Int { return port }
            guard let text = entry as? String else { return nil }
            let parts = text.split(separator: ":")
            if parts.count == 1 { return Int(parts[0]) }
            return ["localhost", "127.0.0.1"].contains(String(parts[0])) ? Int(parts[1]) : nil
        }
    }

    /// Dev container files are JSON with comments and trailing commas. This removes both.
    static func jsonWithoutComments(_ text: String) -> String {
        var result = ""
        var index = text.startIndex
        var inString = false
        while index < text.endIndex {
            let char = text[index]
            let next = text.index(after: index)
            let following = next < text.endIndex ? text[next] : nil
            if inString {
                result.append(char)
                if char == "\\", next < text.endIndex {
                    result.append(text[next])
                    index = text.index(after: next)
                    continue
                }
                if char == "\"" { inString = false }
            } else if char == "/" && following == "/" {
                index = text[index...].firstIndex(of: "\n") ?? text.endIndex
                continue
            } else if char == "/" && following == "*" {
                index = text[next...].range(of: "*/")?.upperBound ?? text.endIndex
                continue
            } else {
                if char == "\"" { inString = true }
                result.append(char)
            }
            index = next
        }
        // shortcut: also changes ", }" inside strings; parse properly if a file needs that.
        return result.replacingOccurrences(of: #",\s*([}\]])"#, with: "$1", options: .regularExpression)
    }

    static func isValid(_ port: Int) -> Bool { (1...65535).contains(port) }
}
