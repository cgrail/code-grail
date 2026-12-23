import SwiftUI
import WorkspaceCore

/// The sections of **Settings** that set which cards, buttons and options **Home** and **Overview** show, and their order.
struct PageLayoutSettings: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        Section {
            Toggle(PageItem.refresh.title, isOn: $model.settings.pageLayout[.refresh])
            toggles(.homeCards)
        } header: {
            Text("Home")
        } footer: {
            Text("Drag a card to change its place on Home. A card or a button that is off does not show.")
        }
        Section {
            Toggle(PageItem.updateAutomatically.title, isOn: $model.settings.pageLayout[.updateAutomatically])
                .help("Shows the check box at the top right of Overview. Without it, the branches still update as set before.")
            toggles(.overviewCards)
        } header: {
            Text("Overview")
        } footer: {
            Text("Overview of a folder shows only the cards that apply to it. Git History, Changed Files, Container or VM, and Network share a row when two of them follow each other.")
        }
        Section("Buttons in Overview") { toggles(.overviewButtons) }
        Section {
            toggles(.worktreeButtons)
        } header: {
            Text("Worktree Buttons in Overview")
        } footer: {
            Text("They show for a project without worktrees. The page of a project with worktrees always shows them.")
        }
    }

    private func toggles(_ section: PageSection) -> some View {
        OrderedToggles(items: model.settings.pageLayout.items(in: section), title: \.title, isShown: { item in
            Binding { model.settings.pageLayout[item] } set: { model.settings.pageLayout[item] = $0 }
        }, move: { item, next in
            model.settings.pageLayout.move(item, before: next, in: section)
        })
    }
}
