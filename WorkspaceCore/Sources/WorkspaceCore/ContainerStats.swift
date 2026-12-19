import Foundation

/// The resource use of a running container, from `container stats`.
public struct ContainerStats: Equatable, Sendable {
    /// The CPU use, where 1 is one full CPU.
    public let cpu: Double
    public let memoryBytes: Int64
    public let memoryLimitBytes: Int64
    /// The bytes that the container received and sent since it started.
    public let receivedBytes: Int64
    public let sentBytes: Int64

    /// Reads the JSON output of `container stats --format json`, per container name.
    /// Returns `nil` for output that it cannot read.
    public static func parse(_ output: String) -> [String: ContainerStats]? {
        guard let data = output.data(using: .utf8),
              let items = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]] else { return nil }
        var result: [String: ContainerStats] = [:]
        for item in items {
            guard let name = item["id"] as? String else { continue }
            func bytes(_ key: String) -> Int64 { (item[key] as? NSNumber)?.int64Value ?? 0 }
            result[name] = ContainerStats(cpu: (item["cpuUtilization"] as? NSNumber)?.doubleValue ?? 0,
                                          memoryBytes: bytes("memoryUsageBytes"), memoryLimitBytes: bytes("memoryLimitBytes"),
                                          receivedBytes: bytes("networkRxBytes"), sentBytes: bytes("networkTxBytes"))
        }
        return result
    }
}

extension ContainerManager {
    /// The resource use of all running editor containers, or `nil` when the tool fails.
    public func stats() async -> [String: ContainerStats]? {
        guard let result = try? await runner.run(Self.tool, ["stats", "--no-stream", "--format", "json"]),
              result.succeeded else { return nil }
        return ContainerStats.parse(result.output)?.filter { $0.key.hasPrefix(ContainerSpec.namePrefix) }
    }
}
