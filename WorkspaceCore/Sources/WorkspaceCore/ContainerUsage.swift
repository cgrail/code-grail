import Foundation

/// The recent resource use of each container, and the data that it received and sent today.
/// The app saves it, so that the data of the day stays after a restart of the app.
public struct ContainerUsage: Codable, Equatable, Sendable {
    /// How many samples each container keeps for the graphs.
    public static let sampleCount = 60

    public struct Traffic: Codable, Equatable, Sendable {
        public var received: Int64
        public var sent: Int64

        public init(received: Int64 = 0, sent: Int64 = 0) {
            self.received = received
            self.sent = sent
        }
    }

    /// The day of `today`, for example `2026-12-19`.
    public private(set) var day = ""
    /// The data that each container received and sent on `day`.
    public private(set) var today: [String: Traffic] = [:]
    /// The last counters of each running container. They count from the start of the container.
    private var counters: [String: Traffic] = [:]
    /// The recent stats of each running container, the oldest first. Not saved.
    public private(set) var samples: [String: [ContainerStats]] = [:]

    private enum CodingKeys: String, CodingKey { case day, today, counters }

    public init() {}

    /// Adds the stats of all running containers. A container that is not in `stats` stopped.
    public mutating func record(_ stats: [String: ContainerStats], day: String) {
        if day != self.day {
            self.day = day
            today = [:]
        }
        var running: [String: Traffic] = [:]
        for (name, sample) in stats {
            let now = Traffic(received: sample.receivedBytes, sent: sample.sentBytes)
            var last = counters[name] ?? Traffic()
            // The counters of a container that started again begin at zero.
            if now.received < last.received || now.sent < last.sent { last = Traffic() }
            today[name, default: Traffic()].received += now.received - last.received
            today[name, default: Traffic()].sent += now.sent - last.sent
            running[name] = now
            samples[name] = (samples[name] ?? []).suffix(Self.sampleCount - 1) + [sample]
        }
        counters = running
        samples = samples.filter { running[$0.key] != nil }
    }

    /// The day of `date` in the time zone of the Mac, for example `2026-12-19`.
    public static func day(of date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// `~/Library/Application Support/CodeGrail/usage.json`.
    public static var standardURL: URL { AppFolders.applicationSupport.appendingPathComponent("usage.json") }

    /// Returns an empty record when the file is missing or cannot be read.
    public static func load(from url: URL = standardURL) -> ContainerUsage {
        (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode(ContainerUsage.self, from: $0) } ?? ContainerUsage()
    }

    public func save(to url: URL = standardURL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(self).write(to: url, options: .atomic)
    }
}
