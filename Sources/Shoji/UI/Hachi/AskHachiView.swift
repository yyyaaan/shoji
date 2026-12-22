import SwiftUI

/// Ask Hachi's window: the glass field, with recent questions or the reply under it.
struct AskHachiView: View {
    @Bindable var hachi: AskHachi
    @Environment(\.zoom) private var zoom

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 29 * zoom, style: .continuous)
        VStack(spacing: 0) {
            field
            if !hachi.suggestions.isEmpty { list }
            switch hachi.stage {
            case .typing: EmptyView()
            case .working: status { ProgressView().controlSize(.small) } text: { Text("Looking… Esc stops it") }
            case .done(let reply): status { Image(systemName: "checkmark") } text: { Self.styled(reply) }
            case .notDone(let reply, let code):
                status { Image(systemName: code == 3 ? "questionmark.circle" : "exclamationmark.triangle") } text: { Self.styled(reply) }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { hachi.height = $0 }
        .foregroundStyle(Palette.text)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        // Behind the content: glass on it blends the text into the backdrop.
        .background { Color.clear.glassEffect(.regular, in: shape) }
        .clipShape(shape)
        .overlay { shape.strokeBorder(.white.opacity(0.16)) }
        .ignoresSafeArea()
    }

    private var field: some View {
        HStack(alignment: .top, spacing: 12 * zoom) {
            HachiPortrait(size: 34 * zoom)
                .padding(.vertical, -4 * zoom)
            if hachi.command.isEmpty {
                Text("Set the command Hachi runs")
                    .foregroundStyle(.white.opacity(0.75))
                    .lineLimit(1)
                Spacer(minLength: 8)
                Button("Settings…") { DogbarHelper.openSettings() }
                    .buttonStyle(.glass)
            } else {
                // The text again, unseen, gives the editor its height: one line to seven, then it scrolls.
                Text(hachi.text.isEmpty ? "Ask Hachi" : hachi.text + (hachi.text.hasSuffix("\n") ? " " : ""))
                    .foregroundStyle(.white.opacity(hachi.text.isEmpty ? 0.5 : 0))
                    .lineLimit(7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityHidden(true)
                    .overlay {
                        PlainTextEditor(text: $hachi.text, font: .systemFont(ofSize: 22 * zoom), isBare: true, isEditable: isEditable)
                            .accessibilityLabel("Ask Hachi")
                            .opacity(isEditable ? 1 : 0.6)
                    }
            }
        }
        .font(.system(size: 22 * zoom))
        .padding(.horizontal, 18 * zoom)
        .padding(.vertical, 15 * zoom)
        .frame(minHeight: 58 * zoom)
    }

    private var isEditable: Bool {
        switch hachi.stage {
        case .typing, .notDone: true
        case .working, .done: false
        }
    }

    private var list: some View {
        VStack(spacing: 2 * zoom) {
            ForEach(Array(hachi.suggestions.enumerated()), id: \.element) { index, question in
                Button { hachi.send(question) } label: { row(question, isSelected: index == hachi.selected) }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(index == hachi.selected ? .isSelected : [])
            }
        }
        .padding(8 * zoom)
        .overlay(alignment: .top) { line }
    }

    private func row(_ question: String, isSelected: Bool) -> some View {
        HStack(spacing: 12 * zoom) {
            Image(systemName: "clock")
                .foregroundStyle(.white.opacity(0.6))
            Text(question.replacing("\n", with: " "))
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .font(.system(size: 14 * zoom))
        .padding(.horizontal, 12 * zoom)
        .padding(.vertical, 8 * zoom)
        .background(.white.opacity(isSelected ? 0.14 : 0), in: .rect(cornerRadius: 14 * zoom))
        .contentShape(.rect)
    }

    private func status(@ViewBuilder icon: () -> some View, text: () -> Text) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12 * zoom) {
            icon()
                .frame(width: 34 * zoom)
                .foregroundStyle(.white.opacity(0.75))
                .accessibilityElement()
                .accessibilityLabel(hachi.stage.label)
            // Unseen, for the height: up to 14 lines, then it scrolls.
            text()
                .lineLimit(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .opacity(0)
                .accessibilityHidden(true)
                .overlay {
                    ScrollView {
                        text()
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                }
        }
        .font(.system(size: 14 * zoom))
        .padding(.horizontal, 18 * zoom)
        .padding(.vertical, 13 * zoom)
        .overlay(alignment: .top) { line }
    }

    private var line: some View {
        Rectangle().fill(.white.opacity(0.12)).frame(height: 1)
    }

    /// Only Markdown's `code` marks: the rest of it would eat characters of file names (`__init__.py`).
    private static func styled(_ reply: String) -> Text {
        let parts = reply.components(separatedBy: "`")
        guard parts.count > 1, !parts.count.isMultiple(of: 2) else { return Text(verbatim: reply) }
        var styled = AttributedString()
        for (index, part) in parts.enumerated() {
            var piece = AttributedString(part)
            if !index.isMultiple(of: 2) { piece.inlinePresentationIntent = .code }
            styled += piece
        }
        return Text(styled)
    }
}

#Preview("Field") {
    let hachi = AskHachi(store: Mock.store(), environment: [:], defaults: nil)
    hachi.open(command: "echo")
    return AskHachiView(hachi: hachi)
        .frame(width: 680, height: 58)
        .padding(60)
        .background(Backdrop())
}

#Preview("Not opened") {
    let hachi = AskHachi(store: Mock.store(), environment: [:], defaults: nil)
    hachi.open(command: "echo 'No match for that. Closest: `web status`, `api status`.'; exit 3;")
    hachi.text = "open the wbe status"
    hachi.send()
    return AskHachiView(hachi: hachi)
        .frame(width: 680, height: 120)
        .padding(60)
        .background(Backdrop())
}
