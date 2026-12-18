import SwiftUI
import WorkspaceCore

struct SettingsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        Form {
            Section("Workspace") {
                LabeledContent("Folder") {
                    Text(model.settings.workspaceRootPath ?? "None").foregroundStyle(.secondary)
                }
                Button("Select Workspace Folder…") { model.chooseWorkspaceRoot() }
            }

            Section {
                Toggle("Firewall: allow only listed hosts", isOn: $model.settings.firewallEnabled)
                Toggle("Read-only root file system", isOn: $model.settings.readOnlyRoot)
                Stepper("CPUs: \(model.settings.cpus)", value: $model.settings.cpus, in: 1...16)
                Stepper("Memory: \(model.settings.memoryGB) GB", value: $model.settings.memoryGB, in: 1...64)
                TextField("More allowed hosts", text: Binding(
                    get: { model.settings.extraAllowedHosts.joined(separator: ", ") },
                    set: { text in
                        model.settings.extraAllowedHosts = text
                            .split(separator: ",")
                            .map { $0.trimmingCharacters(in: .whitespaces) }
                            .filter { !$0.isEmpty }
                    }), prompt: Text("registry.npmjs.org, pypi.org"))
            } header: {
                Text("Containers")
            } footer: {
                Text("Changes apply when an editor starts again. Claude Code and the VS Code server hosts are always allowed.")
            }

            Section {
                Button("Rebuild Image") { model.rebuildImage() }
            } footer: {
                Text("Stops all editors and builds the container image again, for example to get a new Claude Code version.")
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
    }
}
