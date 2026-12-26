import AppKit
import SwiftUI
import WorkspaceCore

/// **Live Map** on **Home**: what happened in the last day in an own or starred repository on GitHub, as a git graph.
/// The pointer on a row shows its details and highlights its pull request. A click opens its page on GitHub.
struct LiveMapCard: View {
    @Environment(\.theme) private var theme
    let repositories: [LiveRepository]
    let now: Date
    /// The repository that the user picked. The first one shows until then, and when the picked one is quiet.
    @AppStorage("liveMapRepository") private var picked = ""
    @State private var hoveredID: String?

    var body: some View {
        let maps = repositories.compactMap { repository in LiveMap(repository, now: now).map { (repository: repository, map: $0) } }
        if let shown = maps.first(where: { $0.repository.name == picked }) ?? maps.first {
            VStack(alignment: .leading, spacing: 12) {
                CardHeader("Live Map", systemImage: "point.topleft.down.to.point.bottomright.curvepath") {
                    HStack(spacing: 12) {
                        people(shown.map.people)
                        Picker("Repository", selection: Binding(get: { shown.repository.name }, set: { picked = $0 })) {
                            ForEach(maps, id: \.repository.name) { Text($0.repository.name).tag($0.repository.name) }
                        }
                        .labelsHidden()
                        .fixedSize()
                        .help("Your repositories and the ones with your star that changed in the last day")
                    }
                }
                rows(shown.map, mainBranch: shown.repository.mainBranch)
            }
            .card()
            // The details of the last rows can cover the next card.
            .zIndex(1)
        }
    }

    private func people(_ people: [LiveRepository.Person]) -> some View {
        HStack(spacing: 8) {
            HStack(spacing: -6) { ForEach(people.prefix(5), id: \.self) { Avatar(person: $0, size: 20) } }
            Text(people.count == 1 ? "1 person today" : "\(people.count) people today").foregroundStyle(.secondary)
        }
        .help(people.map(\.name).formatted())
    }

    private func rows(_ map: LiveMap, mainBranch: String) -> some View {
        let highlighted = map.rows.first { $0.id == hoveredID }
        return VStack(alignment: .leading, spacing: 0) {
            Label(mainBranch, systemImage: "arrow.triangle.branch").font(.caption).chip()
                .padding(.leading, LiveMapRow.timeWidth)
            ForEach(Array(map.rows.enumerated()), id: \.element.id) { index, row in
                LiveMapRow(row: row, laneCount: map.laneCount, isLast: index == map.rows.count - 1,
                           highlighted: highlighted?.pullRequest?.number, color: color(of:))
                    .background(row.id == hoveredID ? AnyShapeStyle(.quaternary.opacity(0.5)) : AnyShapeStyle(.clear),
                                in: RoundedRectangle(cornerRadius: 8))
                    .onHover { isInside in
                        if isInside { hoveredID = row.id } else if hoveredID == row.id { hoveredID = nil }
                    }
                    // Below the row, or above it in the second half of the map.
                    .overlay(alignment: index * 2 < map.rows.count ? .bottomLeading : .topLeading) {
                        if row.id == hoveredID {
                            let isBelow = index * 2 < map.rows.count
                            LiveMapDetails(row: row, now: now)
                                .padding(.leading, LiveMapRow.timeWidth + LiveMapRow.graphWidth(map.laneCount) + 12)
                                // Without a height, the details start at the edge of the row and do not cover it.
                                .frame(height: 0, alignment: isBelow ? .top : .bottom)
                                .allowsHitTesting(false)
                        }
                    }
                    .zIndex(row.id == hoveredID ? 1 : 0)
            }
        }
    }

    private func color(of pullRequest: Int?) -> Color {
        pullRequest.map { theme.map[$0 % theme.map.count] } ?? .secondary
    }
}

/// One event of the map: its time, its part of the graph and what happened.
private struct LiveMapRow: View {
    static let height: CGFloat = 50, timeWidth: CGFloat = 64, laneWidth: CGFloat = 24
    static func graphWidth(_ laneCount: Int) -> CGFloat { CGFloat(laneCount) * laneWidth + 8 }

    let row: LiveMap.Row
    let laneCount: Int
    let isLast: Bool
    /// The pull request under the pointer. The others are pale.
    let highlighted: Int?
    let color: (Int?) -> Color

    var body: some View {
        Button {
            if let url = row.url, url.scheme == "https" { NSWorkspace.shared.open(url) }
        } label: {
            HStack(spacing: 0) {
                Text(row.date.formatted(date: .omitted, time: .shortened))
                    .font(.callout.monospacedDigit()).foregroundStyle(.secondary)
                    .frame(width: Self.timeWidth, alignment: .leading)
                graph.frame(width: Self.graphWidth(laneCount), height: Self.height)
                HStack(spacing: 10) {
                    if row.event == .open { Avatar(person: row.person, size: 30) }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(row.title).fontWeight(.medium).lineLimit(1)
                        HStack(spacing: 6) {
                            Text(row.person.name).foregroundStyle(.secondary)
                            if let pullRequest = row.pullRequest {
                                Text(row.commit == nil ? "#\(String(pullRequest.number))" : pullRequest.title).lineLimit(1)
                                    .foregroundStyle(color(pullRequest.number))
                                    .padding(.horizontal, 6).padding(.vertical, 1)
                                    .background(color(pullRequest.number).opacity(0.12), in: RoundedRectangle(cornerRadius: 4))
                            }
                        }
                        .font(.callout)
                    }
                    Spacer(minLength: 12)
                    Label(status.text, systemImage: status.icon).font(.callout).foregroundStyle(.secondary).fixedSize()
                }
                .padding(.leading, 12).padding(.trailing, 8)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(row.title), \(row.person.name), \(status.text)")
        .accessibilityHint("Opens the page on GitHub")
    }

    private var status: (text: String, icon: String) {
        switch row.event {
        case .open: row.pullRequest?.isDraft == true ? ("Draft", "circle.dashed") : ("Open", "arrow.triangle.pull")
        case .started: ("Started", "plus")
        case .pushed: ("Pushed", "arrow.up")
        case .merged: ("Merged", "checkmark")
        case .closed: ("Closed", "xmark")
        }
    }

    private func x(_ lane: Int) -> CGFloat { CGFloat(lane) * Self.laneWidth + Self.laneWidth / 2 }

    private var graph: some View {
        let meetsMain = row.event == .open || row.event == .merged
        let tint = color(row.pullRequest?.number)
        return Canvas { context, size in
            let middle = size.height / 2
            let main = Path { $0.move(to: CGPoint(x: x(0), y: 0)); $0.addLine(to: CGPoint(x: x(0), y: isLast ? middle : size.height)) }
            context.stroke(main, with: .color(.primary.opacity(0.6)), lineWidth: 2)
            for strand in row.strands {
                var line = context
                if let highlighted, highlighted != strand.pullRequest { line.opacity = 0.25 }
                draw(strand, middle: middle, height: size.height, in: line)
            }
            if row.event == .open {
                let path = Path { $0.move(to: CGPoint(x: x(0), y: middle)); $0.addLine(to: CGPoint(x: size.width + 8, y: middle)) }
                context.stroke(path, with: .color(tint.opacity(0.5)), lineWidth: 1.5)
            }
        }
        .overlay {
            node(tint).position(x: x(meetsMain ? 0 : row.lane), y: Self.height / 2)
        }
    }

    /// The line of a pull request, with a round corner where it meets the main branch.
    private func draw(_ strand: LiveMap.Strand, middle: CGFloat, height: CGFloat, in context: GraphicsContext) {
        let x = x(strand.lane), corner: CGFloat = 8
        for (style, end) in [(strand.above, CGFloat(0)), (strand.below, height)] where style != .none {
            let path = Path { path in
                path.move(to: CGPoint(x: x, y: end))
                if strand.joinsMain {
                    path.addArc(tangent1End: CGPoint(x: x, y: middle), tangent2End: CGPoint(x: self.x(0), y: middle), radius: corner)
                    path.addLine(to: CGPoint(x: self.x(0), y: middle))
                } else {
                    path.addLine(to: CGPoint(x: x, y: middle))
                }
            }
            context.stroke(path, with: .color(color(strand.pullRequest)),
                           style: StrokeStyle(lineWidth: 2, dash: style == .dashed ? [4, 4] : []))
        }
    }

    @ViewBuilder private func node(_ tint: Color) -> some View {
        let background = Color(nsColor: .controlBackgroundColor)
        switch row.event {
        case .pushed:
            Avatar(person: row.person, size: 20).padding(2).background(tint, in: Circle())
        case .open, .started:
            Circle().fill(background).overlay { Circle().strokeBorder(tint, lineWidth: 2.5) }.frame(width: 12, height: 12)
        case .merged, .closed:
            Image(systemName: row.event == .merged ? "checkmark.circle.fill" : "xmark.circle.fill").font(.system(size: 18))
                .foregroundStyle(background, row.event == .merged ? Color.primary : tint)
        }
    }
}

/// The message of a commit or the text of a pull request, while the pointer is on its row.
private struct LiveMapDetails: View {
    @Environment(\.theme) private var theme
    let row: LiveMap.Row
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Avatar(person: row.person, size: 24)
                Text(row.person.name).fontWeight(.medium)
                Text(Age.text(of: row.date, now: now)).foregroundStyle(.secondary)
            }
            Text(row.details.isEmpty ? row.title : row.details).lineLimit(6).fixedSize(horizontal: false, vertical: true)
            if let commit = row.commit {
                Divider()
                HStack(spacing: 8) {
                    if let files = commit.files { Text(files == 1 ? "1 file changed" : "\(files) files changed").foregroundStyle(.secondary) }
                    Text("+\(commit.additions)").foregroundStyle(theme.added)
                    Text("−\(commit.deletions)").foregroundStyle(theme.removed)
                }
                .monospacedDigit()
            }
        }
        .font(.callout)
        .padding(12)
        .frame(width: 340, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(.separator))
        .shadow(color: .black.opacity(0.15), radius: 10, y: 3)
    }
}

/// The picture of a person on GitHub, or the first letter of the name.
private struct Avatar: View {
    let person: LiveRepository.Person
    let size: CGFloat

    var body: some View {
        AsyncImage(url: person.avatar) { $0.resizable() } placeholder: {
            Text(person.name.prefix(1).uppercased()).font(.system(size: size * 0.5, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.quaternary).background(Color(nsColor: .controlBackgroundColor))
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}
