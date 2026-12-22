import SwiftUI

/// The Ask box's window: the glass field with its list, then the question over the real Claude.
struct AskView: View {
    @Bindable var box: AskBox
    /// The chat's terminal.
    let terminal: (any TerminalBackend)?

    @Environment(\.zoom) private var zoom
    /// The window has finished growing; a terminal resized on every frame would garble Claude's screen.
    @State private var hasGrown = false

    static let growth = 0.3

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: (box.showsChat ? 22 : 29) * zoom, style: .continuous)
        VStack(spacing: 0) {
            if box.showsChat {
                chat
            } else {
                VStack(spacing: 0) {
                    field
                    if !box.suggestions.isEmpty { list }
                }
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { box.fieldHeight = $0 }
            }
        }
        .foregroundStyle(Palette.text)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        // Behind the content: glass on it blends the text into the backdrop.
        .background { Color.clear.glassEffect(.regular, in: shape) }
        .clipShape(shape)
        .overlay { shape.strokeBorder(.white.opacity(0.16)) }
        .ignoresSafeArea()
    }

    private var spark: some View {
        Image(systemName: "asterisk")
            .font(.system(size: (box.showsChat ? 14 : 20) * zoom, weight: .semibold))
            .foregroundStyle(.white.opacity(0.75))
            .accessibilityHidden(true)
    }

    // MARK: Field

    private var field: some View {
        HStack(alignment: .firstTextBaseline, spacing: 13 * zoom) {
            spark
            switch box.folder {
            case .ready:
                // The text again, unseen, gives the editor its height: one line to seven, then it scrolls.
                Text(box.text.isEmpty ? "Ask Claude" : box.text + (box.text.hasSuffix("\n") ? " " : ""))
                    .foregroundStyle(.white.opacity(box.text.isEmpty ? 0.5 : 0))
                    .lineLimit(7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityHidden(true)
                    .overlay {
                        PlainTextEditor(text: $box.text, font: .systemFont(ofSize: 22 * zoom), isBare: true)
                            .accessibilityLabel("Ask Claude")
                    }
            case .unset:
                needsFolder("Choose the folder Claude answers from")
            case .missing(let path):
                needsFolder("\(path) isn’t there any more")
            }
        }
        .font(.system(size: 22 * zoom))
        .padding(.horizontal, 20 * zoom)
        .padding(.vertical, 15 * zoom)
        .frame(minHeight: 58 * zoom)
    }

    private func needsFolder(_ message: String) -> some View {
        HStack(spacing: 12 * zoom) {
            Text(message)
                .font(.system(size: 17 * zoom))
                .foregroundStyle(.white.opacity(0.75))
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 8)
            Button("Choose…") { box.chooseFolder() }
                .buttonStyle(.glass)
        }
    }

    private var list: some View {
        VStack(spacing: 2 * zoom) {
            ForEach(Array(box.suggestions.enumerated()), id: \.element.id) { index, suggestion in
                Button { box.send(suggestion) } label: { row(suggestion, isSelected: index == box.selected) }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(index == box.selected ? .isSelected : [])
            }
        }
        .padding(8 * zoom)
        .overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.12)).frame(height: 1) }
    }

    private func row(_ suggestion: AskBox.Suggestion, isSelected: Bool) -> some View {
        HStack(spacing: 12 * zoom) {
            Image(systemName: suggestion.kind == .skill ? "slash.circle" : suggestion.kind == .recent ? "clock" : "return")
                .foregroundStyle(.white.opacity(0.6))
            Text(suggestion.text)
                .lineLimit(1)
                .layoutPriority(1)
            Spacer(minLength: 12)
            if let detail = suggestion.detail {
                Text(detail)
                    .font(.system(size: 12 * zoom))
                    .foregroundStyle(.white.opacity(0.55))
                    .lineLimit(1)
            }
        }
        .font(.system(size: 14 * zoom))
        .padding(.horizontal, 12 * zoom)
        .padding(.vertical, 8 * zoom)
        .background(.white.opacity(isSelected ? 0.14 : 0), in: .rect(cornerRadius: 14 * zoom))
        .contentShape(.rect)
    }

    // MARK: Chat

    private var chat: some View {
        VStack(spacing: 0) {
            HStack(spacing: 11 * zoom) {
                spark
                Text(box.question.replacing("\n", with: " "))
                    .font(.system(size: 15 * zoom, weight: .medium))
                    .lineLimit(1)
                    .help(box.question)
                Spacer(minLength: 12)
                Button("Keep as Thread") { box.keep() }
                    .buttonStyle(.glass)
                    .controlSize(.small)
                    .help("Moves the chat onto the shelf")
            }
            .padding(.horizontal, 18 * zoom)
            .frame(height: 46 * zoom)
            .contentShape(.rect)
            .gesture(WindowDragGesture())
            .allowsWindowActivationEvents(true)
            Group {
                if hasGrown, let terminal {
                    TerminalHost(terminal: terminal, wantsFocus: true)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                } else {
                    Color.clear
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Palette.terminalBackground)
        }
        .task {
            try? await Task.sleep(for: .seconds(Self.growth))
            hasGrown = true
        }
    }
}

#Preview("Field") {
    let store = Mock.store()
    let sessions = TerminalSessions(store: store, context: .current(socketPath: "", supportFolder: FileManager.default.temporaryDirectory))
    let box = AskBox(store: store, sessions: sessions, defaults: nil)
    box.openField(in: .ready("~"))
    box.text = "/"
    return AskView(box: box, terminal: nil)
        .frame(width: 680, height: 300)
        .padding(60)
        .background(Backdrop())
}

#Preview("No folder") {
    let store = Mock.store()
    let sessions = TerminalSessions(store: store, context: .current(socketPath: "", supportFolder: FileManager.default.temporaryDirectory))
    let box = AskBox(store: store, sessions: sessions, defaults: nil)
    box.openField(in: .unset)
    return AskView(box: box, terminal: nil)
        .frame(width: 680, height: 58)
        .padding(60)
        .background(Backdrop())
}
