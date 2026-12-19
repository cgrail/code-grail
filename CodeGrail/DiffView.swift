import SwiftUI
import WorkspaceCore

/// The diff of one file, in one column or side by side.
struct DiffView: View {
    let title: String
    /// `nil` while the diff loads.
    let lines: [DiffLine]?
    let message: String?
    @AppStorage("splitsDiff") private var splits = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(title).fontWeight(.medium).lineLimit(1).truncationMode(.head)
                Spacer()
                Picker("Diff", selection: $splits) {
                    Text("Unified").tag(false)
                    Text("Split").tag(true)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                .help("Show the old and new lines in one column, or side by side")
            }
            .padding(8)
            Divider()
            content
        }
    }

    @ViewBuilder
    private var content: some View {
        if let message {
            ContentUnavailableView("No Diff", systemImage: "doc.text", description: Text(message))
        } else if let lines, lines.isEmpty {
            ContentUnavailableView("No Text Changes", systemImage: "doc",
                                   description: Text("The file is binary, empty, or only its mode changed."))
        } else if let lines {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if splits {
                        ForEach(Array(GitDiff.splitRows(lines).enumerated()), id: \.offset) { _, row in
                            if let hunk = row.left, hunk.kind == .hunk {
                                DiffLineRow(line: hunk, numbers: [nil])
                            } else {
                                HStack(spacing: 0) {
                                    DiffLineRow(line: row.left, numbers: [row.left?.oldNumber])
                                    Divider()
                                    DiffLineRow(line: row.right, numbers: [row.right?.newNumber])
                                }
                            }
                        }
                    } else {
                        ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                            DiffLineRow(line: line, numbers: [line.oldNumber, line.newNumber])
                        }
                    }
                }
                .font(.system(.callout, design: .monospaced))
                .textSelection(.enabled)
            }
        } else if !title.isEmpty {
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            Color.clear
        }
    }
}

/// One line of a diff with its line numbers. An empty `line` fills the space next to a lone change in the split diff.
private struct DiffLineRow: View {
    let line: DiffLine?
    let numbers: [Int?]

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(Array(numbers.enumerated()), id: \.offset) { _, number in
                Text(number.map(String.init) ?? "")
                    .frame(width: 44, alignment: .trailing)
                    .padding(.trailing, 6)
                    .foregroundStyle(.secondary)
            }
            Text(marker).frame(width: 14)
            Text(line?.text ?? "")
                .foregroundStyle(line?.kind == .hunk ? .secondary : .primary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 1)
        .background(background)
    }

    private var marker: String {
        switch line?.kind {
        case .added: return "+"
        case .removed: return "−"
        default: return ""
        }
    }

    private var background: Color {
        switch line?.kind {
        case .added: return .green.opacity(0.15)
        case .removed: return .red.opacity(0.15)
        case .hunk: return .blue.opacity(0.08)
        case nil: return .secondary.opacity(0.06)
        case .context: return .clear
        }
    }
}
