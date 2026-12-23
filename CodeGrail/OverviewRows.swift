import SwiftUI
import WorkspaceCore

/// The cards of an **Overview** in the order of the settings, with one or two cards in a row and a space above each row.
struct OverviewRows<Card: View>: View {
    @Environment(AppModel.self) private var model
    /// The cards that apply to the folder or the group.
    let available: [PageItem]
    @ViewBuilder let card: (PageItem) -> Card

    var body: some View {
        let items = model.settings.pageLayout.shownItems(in: .overviewCards).filter(available.contains)
        ForEach(PageLayout.rows(items), id: \.first) { row in
            if row.count > 1 {
                // A grid row gives its cards the same height.
                Grid(horizontalSpacing: 20) {
                    GridRow {
                        ForEach(row, id: \.self) { item in
                            card(item).frame(width: PageLayout.hasFixedWidth(item, in: row) ? 400 : nil)
                        }
                    }
                }
                .padding(.top, 20)
            } else if let item = row.first {
                // Without pull requests, their card is empty, so it brings its own space.
                card(item).padding(.top, item == .pullRequests ? 0 : 20)
            }
        }
    }
}
