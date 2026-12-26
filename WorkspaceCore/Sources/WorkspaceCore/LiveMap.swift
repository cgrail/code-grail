import Foundation

/// The rows and the lines of the **Live Map** of a repository. The main branch is the lane 0 at the left, and each pull request
/// has a lane next to it: from its start on the main branch up to its merge, or up to its row at the top while it is open.
public struct LiveMap: Equatable, Sendable {
    public enum Event: Equatable, Sendable { case open, started, pushed, merged, closed }
    public enum Line: Equatable, Sendable { case none, dashed, solid }

    /// The part of the lane of a pull request in one row: the line from the top to the middle, and from the middle to the bottom.
    public struct Strand: Equatable, Sendable {
        public let lane: Int
        /// The number of the pull request.
        public let pullRequest: Int
        public var above: Line
        public var below: Line
        /// `true` when the lane meets the main branch in this row: at its start, its merge, and its row at the top.
        public let joinsMain: Bool
    }

    public struct Row: Equatable, Identifiable, Sendable {
        public let id: String
        public let event: Event
        public let date: Date
        public let person: LiveRepository.Person
        /// `nil` for a commit on the main branch.
        public let pullRequest: LiveRepository.PullRequest?
        /// The commit of `pushed`.
        public let commit: LiveRepository.Commit?
        public fileprivate(set) var strands: [Strand] = []

        /// The lane of the event itself.
        public var lane: Int { strands.first { $0.pullRequest == pullRequest?.number }?.lane ?? 0 }
        public var title: String { commit?.title ?? pullRequest?.title ?? "" }
        public var details: String { commit?.body ?? pullRequest?.body ?? "" }
        /// The page on GitHub that a click opens.
        public var url: URL? { commit?.url ?? pullRequest?.url }
    }

    public let rows: [Row]
    /// The number of lanes, with the main branch.
    public let laneCount: Int
    /// The people of the events, the last active first.
    public let people: [LiveRepository.Person]

    public var openCount: Int { rows.count { $0.event == .open } }

    /// The map of the last day, or `nil` when nothing happened. The open pull requests come first, then the newest `limit` events.
    public init?(_ repository: LiveRepository, now: Date = .now, limit: Int = 12) {
        let isNew = { (date: Date?) in date.map { now.timeIntervalSince($0) < LiveRepositories.period } ?? false }
        let all = repository.pullRequests
        // The commits of a pull request and of its merge are on the main branch too.
        let known = Set(all.flatMap { $0.commits.map(\.oid) + [$0.mergeCommit].compactMap { $0 } })
        var events = repository.commits.filter { !known.contains($0.oid) }.map { Self.row(.pushed, $0.date, nil, $0) }
        for pullRequest in all {
            events.append(Self.row(.started, pullRequest.createdAt, pullRequest))
            events += pullRequest.commits.map { Self.row(.pushed, $0.date, pullRequest, $0) }
            if let date = pullRequest.mergedAt { events.append(Self.row(.merged, date, pullRequest)) }
            else if let date = pullRequest.closedAt { events.append(Self.row(.closed, date, pullRequest)) }
        }
        events = Array(events.filter { isNew($0.date) }.sorted { $0.date > $1.date }.prefix(limit))
        let open = all.filter { $0.isOpen && isNew($0.updatedAt) }.map { Self.row(.open, $0.updatedAt, $0) }
        var rows = open + events
        guard !rows.isEmpty else { return nil }
        people = rows.reduce(into: []) { if !$0.contains($1.person) { $0.append($1.person) } }
        laneCount = Self.addStrands(to: &rows, openCount: open.count)
        self.rows = rows
    }

    private static func row(_ event: Event, _ date: Date, _ pullRequest: LiveRepository.PullRequest?,
                            _ commit: LiveRepository.Commit? = nil) -> Row {
        let person = event == .merged ? pullRequest?.mergedBy : nil
        return Row(id: "\(event) \(pullRequest?.number ?? 0) \(commit?.oid ?? "")", event: event, date: date,
                   person: person ?? commit?.author ?? pullRequest?.author ?? .init(name: "", avatar: nil),
                   pullRequest: pullRequest, commit: commit)
    }

    /// Gives each pull request the first free lane and adds its line to the rows. Returns the number of lanes.
    private static func addStrands(to rows: inout [Row], openCount: Int) -> Int {
        /// The last row of each lane. The main branch never ends.
        var ends = [Int.max]
        let numbers = rows.compactMap(\.pullRequest?.number).reduce(into: [Int]()) { if !$0.contains($1) { $0.append($1) } }
        for number in numbers {
            let own = rows.indices.filter { rows[$0].pullRequest?.number == number }
            // Commits can be older than the pull request, so the line starts at its oldest row.
            let start = own.contains { rows[$0].event == .started } ? own.last : nil
            // Without a start in the map, the line comes from below. An open pull request without an event has only its own row.
            let newest = own.first { $0 >= openCount }
            let last = start ?? (newest == nil ? own[0] : rows.count - 1)
            let lane = ends.firstIndex { $0 < own[0] } ?? ends.endIndex
            if lane == ends.endIndex { ends.append(last) } else { ends[lane] = last }
            for index in own[0]...last {
                let line = { (isSolid: Bool) in isSolid ? Line.solid : .dashed }
                let isEnd = index == start || (index == own[0] && [.open, .merged].contains(rows[index].event))
                rows[index].strands.append(Strand(lane: lane, pullRequest: number,
                                                  above: index == own[0] ? .none : line(index > newest ?? .max),
                                                  below: index == start || newest == nil ? .none : line(index >= newest ?? .max),
                                                  joinsMain: isEnd))
            }
        }
        return ends.count
    }
}
