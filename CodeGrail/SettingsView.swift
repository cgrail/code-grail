import SwiftUI
import WorkspaceCore

/// A page of **Settings**: a sub view with **Back** in the toolbar.
enum SettingsPage: CaseIterable {
    case general, appearance, editors, containers, views, home, overview

    var title: String {
        switch self {
        case .general: "General"
        case .appearance: "Appearance"
        case .editors: "Editors"
        case .containers: "Containers"
        case .views: "Views"
        case .home: "Home"
        case .overview: "Overview"
        }
    }

    var summary: String {
        switch self {
        case .general: "Workspace folder and links from GitHub"
        case .appearance: "Theme, accent color and terminal colors"
        case .editors: "VS Code, terminal, updates of branches, start and stop"
        case .containers: "File system, CPUs, memory and image"
        case .views: "The views at the top of the window"
        case .home: "The cards of Home"
        case .overview: "The cards and buttons of Overview"
        }
    }

    var systemImage: String {
        switch self {
        case .general: "gearshape"
        case .appearance: "paintbrush"
        case .editors: "chevron.left.forwardslash.chevron.right"
        case .containers: "shippingbox"
        case .views: "menubar.rectangle"
        case .home: "house"
        case .overview: "square.grid.2x2"
        }
    }
}

/// The settings of the app in the main window: the list of the pages, or the page that the user selected.
struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme

    var body: some View {
        GeometryReader { geometry in
            Form {
                switch model.settingsPage {
                case nil: pages
                case .general: general
                case .appearance: appearance
                case .editors: editors
                case .containers: containers
                case .views: views
                case .home: HomeSettings()
                case .overview: OverviewSettings()
                }
            }
            // Each page starts at its top.
            .id(model.settingsPage)
            .formStyle(.grouped)
            // The form fills the page, so the scroll bar is at its edge. The margins keep the rows 680 points wide.
            .contentMargins(.horizontal, max(0, (geometry.size.width - 680) / 2), for: .scrollContent)
        }
        .background(theme.page)
    }

    private var pages: some View {
        Section {
            ForEach(SettingsPage.allCases, id: \.self) { page in
                Button { model.settingsPage = page } label: {
                    HStack(spacing: 12) {
                        IconBadge(systemImage: page.systemImage, color: theme.accent)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(page.title).fontWeight(.medium)
                            Text(page.summary).font(.callout).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(.tertiary).accessibilityHidden(true)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private var general: some View {
        Section("Workspace") {
            LabeledContent("Folder") {
                Text(model.settings.workspaceRootPath ?? "None").foregroundStyle(.secondary)
            }
            Button("Select Workspace Folder…") { model.chooseWorkspaceRoot() }
        }

        Section {
            RepositoryLinkSetting()
        } header: {
            Text("Links from GitHub")
        } footer: {
            Text("Select Code Grail to open the links of Open with GitHub Desktop on github.com in this app. The browser then asks to open Code Grail.")
        }
    }

    @ViewBuilder
    private var appearance: some View {
        @Bindable var model = model
        Section {
            Picker("Theme", selection: $model.settings.appearance) {
                ForEach(AppAppearance.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .help("Light, dark or retro, for the app, VS Code and the terminal")
            Picker("Accent color", selection: $model.settings.theme) {
                ForEach(AppTheme.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .disabled(model.settings.appearance == .retro)
            .help("The color of buttons, links and selected items. Retro has its own colors.")
            Picker("Terminal colors", selection: $model.settings.terminalMatchesApp) {
                Text("Dark").tag(false)
                Text("Same as the app").tag(true)
            }
            .help("Dark keeps the colors of your Ghostty settings, also when the app is light.")
        } footer: {
            Text("VS Code changes between light and dark at once. Retro applies to VS Code when an editor starts again.")
        }
    }

    @ViewBuilder
    private var editors: some View {
        @Bindable var model = model
        Section {
            Picker("Open projects in", selection: Binding(
                get: { WorkView.shown(picked: nil, default: model.settings.defaultView, isProject: false, hidden: model.settings.hiddenViews) },
                set: { model.settings.defaultView = $0 })) {
                let views = WorkView.openable.filter { !model.settings.hiddenViews.contains($0) }
                ForEach(views.isEmpty ? [.overview] : views, id: \.self) { Text($0.title).tag($0) }
            }
            Toggle("Terminal tabs on the left", isOn: $model.settings.terminalTabsOnLeft)
                .help("Show the tabs of the terminal in a column on the left, not in a bar at the top.")
            Picker("Terminal", selection: Binding(
                get: { model.defaultTerminal },
                set: { model.settings.defaultTerminal = $0.id })) {
                ForEach(TerminalProfile.all(macShells: model.terminals.macShells), id: \.self) { Text($0.title).tag($0) }
            }
            .help("The shell that a new terminal tab runs: fish in the container, or a shell on the Mac. Installs and Ask Claude run in the shell on the Mac of this setting, else in fish.")
            Picker("Assistant in VS Code", selection: $model.settings.editorAssistant) {
                ForEach(EditorAssistant.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .help("Claude Code turns off the chat and the AI features that VS Code has built in, like Copilot.")
            Toggle("Update branches after each fetch", isOn: $model.settings.autoUpdateBranches)
                .help("Moves each branch forward to its upstream branch when it has no own commits. The app fetches every 5 minutes.")
            Picker("Start when the app starts", selection: $model.settings.warmStartCount) {
                Text("No editors").tag(0)
                ForEach(1...AppSettings.maxRecentTargets, id: \.self) { count in
                    Text(count == 1 ? "The last used editor" : "The \(count) last used editors").tag(count)
                }
            }
            Picker("Stop editors not in use after", selection: $model.settings.idleStopMinutes) {
                Text("Never").tag(0)
                ForEach([15, 30, 60, 120], id: \.self) { minutes in
                    Text("\(minutes) minutes").tag(minutes)
                }
            }
        } footer: {
            Text("The assistant applies when an editor starts again. The app stops an editor and its container terminals if you did not select them for this time. If you select it again, it starts again.")
        }
    }

    @ViewBuilder
    private var containers: some View {
        @Bindable var model = model
        Section {
            Toggle("Read-only root file system", isOn: $model.settings.readOnlyRoot)
            Stepper("CPUs: \(model.settings.cpus)", value: $model.settings.cpus, in: 1...16)
            Stepper("Memory: \(model.settings.memoryGB) GB", value: $model.settings.memoryGB, in: AppSettings.memoryRangeGB)
                .help("The memory of each container and VM. The Sandbox card of a project can give the project a different value.")
        } footer: {
            Text("Changes apply when an editor starts again. Network Access in the Sandbox card of a project sets the hosts that its containers and VMs can reach. Port Forwarding in Network Access of each folder sets its forwarded ports.")
        }

        Section {
            Button("Rebuild Image") { model.rebuildImage() }
        } footer: {
            Text("Stops all editors and builds the container images of the projects again, for example to get a new Claude Code version.")
        }
    }

    private var views: some View {
        Section {
            ViewsSetting()
        } footer: {
            Text("Drag a view to change its place at the top of the window. A view that is off has no place there and no shortcut. A link in a card still opens it. Overview is always first.")
        }
    }
}
