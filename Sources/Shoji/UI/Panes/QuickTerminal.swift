import SwiftUI

/// The ⌘K quick terminal or mdv reading a file, the content of its `FloatingPanel`; see `TerminalSessions.Popup`.
struct QuickTerminal: View {
    let popup: TerminalSessions.Popup

    @Environment(\.zoom) private var zoom

    /// Wide and a little above centre, like Spotlight, so it doesn't read as one more pane; at least 18 pt inside the window.
    static func place(in parent: CGRect, zoom: Double) -> CGRect {
        let width = min(max(parent.width * 2 / 3, 560), parent.width - 36)
        let height = min(300 * zoom, parent.height - 36)
        let top = max((parent.height - height) * 0.4, 18)
        return CGRect(x: parent.midX - width / 2, y: parent.maxY - top - height, width: width, height: height)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
                .gesture(WindowDragGesture())
                .allowsWindowActivationEvents(true)
            TerminalHost(terminal: popup.backend, wantsFocus: true)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
        }
        .background(Palette.terminalBackground)
        .ignoresSafeArea()
    }

    private var header: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10 * zoom) {
                title
                Spacer(minLength: 8)
                hint
            }
            VStack(alignment: .leading, spacing: 2 * zoom) {
                title
                hint
            }
        }
        .foregroundStyle(Palette.text)
        .padding(.horizontal, 16 * zoom)
        .padding(.vertical, 8 * zoom)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: .rect)
    }

    private var title: some View {
        HStack(spacing: 10 * zoom) {
            Image(systemName: popup.reader == nil ? "terminal" : "doc.richtext")
                .font(.system(size: 13 * zoom, weight: .semibold))
            Text(popup.reader?.file ?? "Quick terminal")
                .font(.system(size: 14 * zoom, weight: .semibold))
                .fixedSize()
            // Counts as a short folder when deciding whether the hint fits beside it; truncates from there.
            Text(popup.thread.displayFolder)
                .font(.system(size: 12 * zoom, weight: .medium, design: .monospaced))
                .foregroundStyle(.white.opacity(0.72))
                .lineLimit(1)
                .truncationMode(.head)
                .frame(minWidth: 0, idealWidth: 120 * zoom, alignment: .leading)
        }
    }

    private var hintText: String {
        if let reader = popup.reader { return reader.finished ? "q or Esc to close" : "q to close" }
        return popup.running == nil ? "Esc or ⌘K to close" : "⌘K keeps it running as a thread"
    }

    private var hint: some View {
        Text(hintText)
            .font(.system(size: 11 * zoom, weight: .medium))
            .foregroundStyle(.white.opacity(0.5))
            .fixedSize()
    }
}
