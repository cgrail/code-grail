import SwiftUI

/// A list with a switch for each item. A drag of a row changes the order of the items.
/// One row of a form holds all of them, because a form does not move its own rows.
struct OrderedToggles<Item: Hashable & Sendable>: View {
    let items: [Item]
    let title: (Item) -> String
    let isShown: (Item) -> Binding<Bool>
    /// Moves the first item in front of the second one, or to the end without it.
    let move: (Item, Item?) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ForEach(items, id: \.self) { row($0) }
                .reorderable()
        }
        .reorderContainer(for: Item.self, itemID: \.self) { difference in
            guard let item = difference.sources.first else { return }
            switch difference.destination.position {
            case .before(let next): withAnimation { move(item, next) }
            case .end: withAnimation { move(item, nil) }
            }
        }
    }

    private func row(_ item: Item) -> some View {
        let isFirst = item == items.first
        let isLast = item == items.last
        let index = items.firstIndex(of: item) ?? 0
        let up = { withAnimation { move(item, items[index - 1]) } }
        let down = { withAnimation { move(item, index + 2 < items.count ? items[index + 2] : nil) } }
        return HStack(spacing: 10) {
            Image(systemName: "line.3.horizontal").foregroundStyle(.tertiary).accessibilityHidden(true)
            Text(title(item))
            Spacer()
            Toggle(title(item), isOn: isShown(item)).labelsHidden().toggleStyle(.switch)
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) { if !isLast { Divider() } }
        .help("Drag to change the order")
        .contextMenu {
            Button("Move Up", action: up).disabled(isFirst)
            Button("Move Down", action: down).disabled(isLast)
        }
        .accessibilityActions {
            if !isFirst { Button("Move Up", action: up) }
            if !isLast { Button("Move Down", action: down) }
        }
    }
}
