import Charts
import SwiftUI
import WorkspaceCore

/// The container of a worktree in the overview: its status, its buttons and its resource use.
struct ContainerSection: View {
    @Environment(AppModel.self) private var model
    let target: EditorTarget
    /// The connections that the firewall blocked, or `nil` when the firewall is off.
    let blocked: Int?

    var body: some View {
        let session = model.sessions[target.path]
        Section("Container") {
            HStack(spacing: 8) {
                status(session?.state)
                if let session {
                    Text(session.containerName).foregroundStyle(.secondary).textSelection(.enabled)
                }
                Spacer()
                ForEach(WorkView.openable, id: \.self) { view in
                    Button { model.terminals.pickedViews[target.path] = view } label: {
                        if view == .editor {
                            // The brand rules of VS Code allow its blue icon, unchanged, with the words "Open in VS Code".
                            Label { Text("Open in VS Code") } icon: {
                                Image("VSCodeIcon").resizable().scaledToFit().frame(width: 14, height: 14)
                            }
                        } else {
                            Text("Open \(view.title)")
                        }
                    }
                }
                Button(session == nil ? "Start" : "Restart") { model.restartEditor(for: target) }
            }
            // The row shows as soon as the container has a session; the first stats come some seconds later.
            if let name = session?.containerName {
                let samples = model.usage.samples[name] ?? []
                let stats = samples.last
                HStack(alignment: .top, spacing: 16) {
                    graph(stats.map { $0.cpu.formatted(.percent.precision(.fractionLength(0...1))) + " CPU" },
                          values: samples.map(\.cpu), maximum: max(samples.map(\.cpu).max() ?? 0, 0.1))
                        .help("CPU use in the last minutes, where 100% is one full CPU")
                    graph(stats.map { $0.memoryBytes.formatted(.byteCount(style: .memory)) + " of "
                          + $0.memoryLimitBytes.formatted(.byteCount(style: .memory)) },
                          values: samples.map { Double($0.memoryBytes) }, maximum: Double(max(stats?.memoryLimitBytes ?? 1, 1)))
                        .help("Memory use in the last minutes")
                    VStack(alignment: .leading, spacing: 6) {
                        let today = model.usage.today[name] ?? ContainerUsage.Traffic()
                        Label("Today ↓ " + today.received.formatted(.byteCount(style: .file))
                              + "  ↑ " + today.sent.formatted(.byteCount(style: .file)), systemImage: "network")
                            .help("Data that the container received and sent today")
                        if let blocked {
                            Label("\(blocked) blocked", systemImage: "xmark.octagon")
                                .foregroundStyle(blocked > 0 ? Color.red : Color.secondary)
                                .help("Connections that the firewall blocked")
                        }
                    }
                }
                .font(.callout)
                .foregroundStyle(.secondary)
                .monospacedDigit()
            }
        }
    }

    /// A value with a small area graph of its recent samples, from 0 to `maximum`. A `nil` title shows "Loading…".
    private func graph(_ title: String?, values: [Double], maximum: Double) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title ?? "Loading…")
            Chart(Array(values.enumerated()), id: \.offset) { sample in
                // The newest sample is at the right edge.
                AreaMark(x: .value("Sample", ContainerUsage.sampleCount - values.count + sample.offset), y: .value("Use", sample.element))
                    .foregroundStyle(.tint.opacity(0.4))
            }
            .chartXScale(domain: 0...(ContainerUsage.sampleCount - 1))
            .chartYScale(domain: 0...maximum)
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .frame(width: 140, height: 32)
        }
    }

    private func status(_ state: EditorState?) -> some View {
        let (text, icon, color): (String, String, Color) = switch state {
        case .starting(let step): (step.label, "hourglass.circle.fill", .orange)
        case .running: ("Running", "play.circle.fill", .green)
        case .failed(let message): ("Failed: " + message, "exclamationmark.triangle.fill", .red)
        case .missingContainerTool: ("The container tool is missing", "exclamationmark.triangle.fill", .red)
        case nil: ("Stopped", "stop.circle", .secondary)
        }
        return Label { Text(text).lineLimit(1).help(text) } icon: { Image(systemName: icon).foregroundStyle(color) }
    }
}
