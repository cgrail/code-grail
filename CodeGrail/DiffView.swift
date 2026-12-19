import AppKit
import SwiftUI
import WorkspaceCore

/// The diff of one file, in one column or side by side.
struct DiffView: View {
    let title: String
    /// `nil` while the diff loads.
    let lines: [DiffLine]?
    let message: String?
    @AppStorage("splitsDiff") private var splits = false
    @AppStorage("wrapsDiff") private var wraps = true
    /// The view that reads the diff also reads this setting, because git leaves out the whitespace changes.
    static let whitespaceKey = "showsWhitespaceChanges"
    @AppStorage(DiffView.whitespaceKey) private var showsWhitespace = true
    /// The width of one character of the diff font.
    private static let characterWidth = ("M" as NSString).size(withAttributes: [.font: NSFont.monospacedSystemFont(
        ofSize: NSFont.preferredFont(forTextStyle: .callout).pointSize, weight: .regular)]).width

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
                Menu {
                    Toggle("Wrap Lines", isOn: $wraps)
                    Toggle("Show Whitespace Changes", isOn: $showsWhitespace)
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .help("Options of the diff")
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
            ContentUnavailableView("No Text Changes", systemImage: "doc", description: Text(showsWhitespace
                ? "The file is binary, empty, or only its mode changed."
                : "The file is binary, empty, or only its mode or whitespace changed."))
        } else if let lines {
            GeometryReader { proxy in
                ScrollView(wraps ? .vertical : [.vertical, .horizontal]) {
                    rows(lines, width: wraps ? nil : textWidth(lines, viewWidth: proxy.size.width))
                        .font(.system(.callout, design: .monospaced))
                        .textSelection(.enabled)
                        .background { if !wraps { VisibleScrollBars() } }
                }
                // A new scroll view when the option changes, so that wrapped lines get the usual scroll bars again.
                .id(wraps)
            }
        } else if !title.isEmpty {
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            Color.clear
        }
    }
}

extension DiffView {
    /// `textWidth` is the width of each text column when lines do not wrap, else `nil`.
    private func rows(_ lines: [DiffLine], width textWidth: CGFloat?) -> some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            if splits {
                ForEach(Array(GitDiff.splitRows(lines).enumerated()), id: \.offset) { _, row in
                    if let hunk = row.left, hunk.kind == .hunk {
                        DiffLineRow(line: hunk, numbers: [nil], textWidth: textWidth.map { 2 * $0 + DiffLineRow.gutter(1) + 1 })
                    } else {
                        HStack(spacing: 0) {
                            DiffLineRow(line: row.left, numbers: [row.left?.oldNumber], textWidth: textWidth)
                            Divider()
                            DiffLineRow(line: row.right, numbers: [row.right?.newNumber], textWidth: textWidth)
                        }
                    }
                }
            } else {
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    DiffLineRow(line: line, numbers: [line.oldNumber, line.newNumber], textWidth: textWidth)
                }
            }
        }
    }

    /// The longest line, or the free space of the view if it is wider. All rows then have the same width.
    // shortcut: counts a tab as 8 characters and each character as one font width. Measure the text if wide characters look cut.
    private func textWidth(_ lines: [DiffLine], viewWidth: CGFloat) -> CGFloat {
        let longest = lines.lazy.filter { $0.kind != .hunk }
            .map { $0.text.count + $0.text.filter { $0 == "\t" }.count * 7 }.max() ?? 0
        let columns: CGFloat = splits ? 2 : 1
        let free = (viewWidth - (splits ? 1 : 0)) / columns - DiffLineRow.gutter(splits ? 1 : 2)
        return max(CGFloat(longest) * Self.characterWidth + 8, free)
    }
}

/// Keeps the scroll bars of the scroll view around it visible, so that the reader sees that long lines go on.
/// Overlay scroll bars of macOS show only while the view scrolls.
// shortcut: reaches into the AppKit scroll view of SwiftUI. Use a SwiftUI option if one can force scroll bars on macOS.
private struct VisibleScrollBars: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { Probe() }
    func updateNSView(_ nsView: NSView, context: Context) {}

    final class Probe: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let scrollView = enclosingScrollView else { return }
            scrollView.scrollerStyle = .legacy
            scrollView.autohidesScrollers = false
        }
    }
}

/// One line of a diff with its line numbers. An empty `line` fills the space next to a lone change in the split diff.
private struct DiffLineRow: View {
    let line: DiffLine?
    let numbers: [Int?]
    /// The width of the text when lines do not wrap, else `nil`.
    let textWidth: CGFloat?

    /// The width of the line numbers and the marker in front of the text.
    static func gutter(_ numbers: Int) -> CGFloat { CGFloat(numbers) * 50 + 14 }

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
                .fixedSize(horizontal: textWidth != nil, vertical: false)
                .frame(width: textWidth, alignment: .leading)
                .frame(maxWidth: textWidth == nil ? .infinity : nil, alignment: .leading)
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
