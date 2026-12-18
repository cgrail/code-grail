import AppKit
import SwiftUI
import WorkspaceCore

/// Shows the step of a start, the time since the start and, on request, the log.
struct StartingView: View {
    let step: StartStep
    let session: EditorSession
    @AppStorage("showsStartLog") private var showsLog = false

    var body: some View {
        VStack(spacing: 10) {
            ProgressView()
            Text(step.label).font(.headline)
            if !step.detail.isEmpty {
                Text(step.detail).foregroundStyle(.secondary)
            }
            TimelineView(.periodic(from: session.startedAt, by: 1)) { context in
                Text("Time: " + StartLog.elapsedText(seconds: context.date.timeIntervalSince(session.startedAt)))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            LogControls(log: session.log.text, showsLog: $showsLog)
            if showsLog {
                LogPanel(log: session.log.text)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.background)
    }
}

/// Shows why a start failed, with the log open.
struct StartFailedView: View {
    let message: String
    let session: EditorSession
    let tryAgain: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle").font(.largeTitle).foregroundStyle(.secondary)
            Text("The Editor Did Not Start").font(.headline)
            Text(message).font(.callout.monospaced()).textSelection(.enabled).multilineTextAlignment(.center)
            HStack {
                Button("Try Again", action: tryAgain)
                CopyLogButton(log: session.log.text)
            }
            LogPanel(log: session.log.text)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.background)
    }
}

private struct LogControls: View {
    let log: String
    @Binding var showsLog: Bool

    var body: some View {
        HStack {
            Button(showsLog ? "Hide Log" : "Show Log") { showsLog.toggle() }
            CopyLogButton(log: log)
        }
    }
}

private struct CopyLogButton: View {
    let log: String

    var body: some View {
        Button("Copy Log") {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(log, forType: .string)
        }
        .disabled(log.isEmpty)
    }
}

/// The log in a scroll view that follows new lines.
private struct LogPanel: View {
    let log: String

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                Text(log.isEmpty ? "No output yet." : log)
                    .font(.caption.monospaced())
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
                Color.clear.frame(height: 1).id("end")
            }
            .onChange(of: log) { proxy.scrollTo("end", anchor: .bottom) }
            .onAppear { proxy.scrollTo("end", anchor: .bottom) }
        }
        .frame(maxWidth: 820, maxHeight: 340)
        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 6))
    }
}
