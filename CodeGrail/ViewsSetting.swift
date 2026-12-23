import SwiftUI
import WorkspaceCore

/// **Views** in **Settings**: turns the views at the top of the window on and off. A drag of a row changes their order.
struct ViewsSetting: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        OrderedToggles(items: model.settings.orderedViews, title: \.title, isShown: isShown) { view, next in
            model.settings.moveView(view, before: next)
        }
    }

    private func isShown(_ view: WorkView) -> Binding<Bool> {
        Binding(
            get: { !model.settings.hiddenViews.contains(view) },
            set: { shown in
                model.settings.hiddenViews.removeAll { $0 == view }
                guard !shown else { return }
                model.settings.hiddenViews.append(view)
                // The folders that show the view go back to their default view.
                model.terminals.pickedViews = model.terminals.pickedViews.filter { $0.value != view }
            })
    }
}
