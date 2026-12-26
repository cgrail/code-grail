import Foundation

/// A card, a button or an option of **Home** or **Overview** that the user can hide.
/// The raw values are part of the stored settings: do not rename them.
public enum PageItem: String, CaseIterable, Sendable {
    // Home
    case refresh, liveMap, gitHubProjects, cloneAddress, projects, recentChanges, diskSpace
    // The cards of Overview
    case history, changedFiles, commands, sandbox, container, network, branches, pullRequests
    // The header of Overview
    case updateAutomatically, fetch, push, mainBranch, folderSizes, openOnMac
    case newBranch, checkOutBranch, checkOutPullRequest

    public var title: String {
        switch self {
        case .refresh: return "Refresh"
        case .liveMap: return "Live Map"
        case .gitHubProjects: return "Projects on GitHub"
        case .cloneAddress: return "Clone a Repository"
        case .projects: return "Projects"
        case .recentChanges: return "Recent Branches and Pull Requests"
        case .diskSpace: return "Disk Space"
        case .history: return "Git History"
        case .changedFiles: return "Changed Files"
        case .commands: return "Commands"
        case .sandbox: return "Sandbox"
        case .container: return "Container or VM"
        case .network: return "Network"
        case .branches: return "Branches"
        case .pullRequests: return "Pull Requests"
        case .updateAutomatically: return "Update Automatically"
        case .fetch: return "Fetch"
        case .push: return "Push"
        case .mainBranch: return "Update, Rebase, Merge or Reset"
        case .folderSizes: return "Folder Sizes"
        case .openOnMac: return "Open on the Mac"
        case .newBranch: return "New Branch"
        case .checkOutBranch: return "Check Out Branch"
        case .checkOutPullRequest: return "Check Out Pull Request"
        }
    }

    /// Two of these cards that follow each other share a row. The other cards use the full width.
    var sharesRow: Bool { self == .history || self == .container || isNarrow }

    /// Next to a card that is not narrow, the card has a fixed width.
    var isNarrow: Bool { self == .changedFiles || self == .network }
}

/// The items of a page that the user can put in a different order.
public enum PageSection: CaseIterable, Sendable {
    case homeCards, overviewCards, overviewButtons, worktreeButtons

    /// The items in the standard order.
    public var items: [PageItem] {
        switch self {
        case .homeCards: return [.liveMap, .gitHubProjects, .cloneAddress, .projects, .recentChanges, .diskSpace]
        case .overviewCards: return [.history, .changedFiles, .commands, .sandbox, .container, .network, .branches, .pullRequests]
        case .overviewButtons: return [.fetch, .push, .mainBranch, .folderSizes, .openOnMac]
        case .worktreeButtons: return [.newBranch, .checkOutBranch, .checkOutPullRequest]
        }
    }
}

/// Which items **Home** and **Overview** show, and their order. It keeps the names of items from a newer version.
public struct PageLayout: Codable, Equatable, Sendable {
    private var hidden: [String] = []
    private var order: [String] = []

    public init() {}

    /// `true` when the page shows `item`.
    public subscript(item: PageItem) -> Bool {
        get { !hidden.contains(item.rawValue) }
        set {
            hidden.removeAll { $0 == item.rawValue }
            if !newValue { hidden.append(item.rawValue) }
        }
    }

    /// All items of `section` in the order of the user. An item that the saved order does not have comes last.
    public func items(in section: PageSection) -> [PageItem] {
        let saved = order.compactMap(PageItem.init).filter(section.items.contains)
        return saved + section.items.filter { !saved.contains($0) }
    }

    /// The items of `section` that the page shows, in the order of the user.
    public func shownItems(in section: PageSection) -> [PageItem] { items(in: section).filter { self[$0] } }

    /// Moves `item` in front of `next`, or to the end of `section` without `next`. An item of another section stays.
    public mutating func move(_ item: PageItem, before next: PageItem?, in section: PageSection) {
        guard item != next, section.items.contains(item) else { return }
        var items = items(in: section).filter { $0 != item }
        items.insert(item, at: next.flatMap(items.firstIndex) ?? items.endIndex)
        let names = items.map(\.rawValue)
        order = order.filter { !names.contains($0) } + names
    }

    /// Puts the cards of **Overview** in rows of one or two cards.
    public static func rows(_ items: [PageItem]) -> [[PageItem]] {
        items.reduce(into: []) { rows, item in
            if item.sharesRow, let last = rows.last, last.count == 1, last[0].sharesRow {
                rows[rows.count - 1].append(item)
            } else {
                rows.append([item])
            }
        }
    }

    /// `true` when `item` has a fixed width in `row`: a narrow card next to a wide one.
    public static func hasFixedWidth(_ item: PageItem, in row: [PageItem]) -> Bool {
        item.isNarrow && row.contains { !$0.isNarrow }
    }
}
