import AppKit
import SwiftUI

/// One plain-text note (⇧⌘K) in a temporary window; only its text is kept, in `memo.md`, shared with the dog's Memo.
@MainActor @Observable
final class Scratchpad {
    var text: String {
        didSet { scheduleSave() }
    }
    var isOpen = false
    /// Its window has the keyboard; ⇧⌘K and ⌘W close it only then.
    var isKey = false
    /// Bumped to bring its window back to the keyboard.
    private(set) var focusRequest = 0
    @ObservationIgnored private let fileURL: URL?
    @ObservationIgnored private let saveDelay: Duration
    @ObservationIgnored private var pendingSave: Task<Void, Never>?
    /// What the file holds, so an unread or unchanged note is never written over.
    @ObservationIgnored private var savedText: String
    @ObservationIgnored private var watcher: DispatchSourceFileSystemObject?

    init(fileURL: URL?, saveDelay: Duration = .milliseconds(500)) {
        self.fileURL = fileURL
        self.saveDelay = saveDelay
        let saved = fileURL.flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
        text = saved
        savedText = saved
    }

    func toggle() {
        if !isOpen {
            reloadIfChanged()
            isOpen = true
        } else if isKey { close() } else { focusRequest += 1 }
    }

    /// Atomic saves replace the file (a new inode), so its folder is watched.
    func watch() {
        guard watcher == nil, let folder = fileURL?.deletingLastPathComponent() else { return }
        let descriptor = open(folder.path(percentEncoded: false), O_EVTONLY)
        guard descriptor >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: descriptor, eventMask: .write, queue: .main)
        source.setEventHandler { [weak self] in MainActor.assumeIsolated { self?.reloadIfChanged() } }
        source.setCancelHandler { Darwin.close(descriptor) }
        source.resume()
        watcher = source
    }

    /// Takes the file's text when the dog changed it; typing here not yet saved wins.
    func reloadIfChanged() {
        guard let fileURL, text == savedText,
              let disk = try? String(contentsOf: fileURL, encoding: .utf8), disk != savedText else { return }
        savedText = disk
        text = disk
    }

    func close() {
        isOpen = false
        isKey = false
        saveNow()
    }

    func saveNow() {
        pendingSave?.cancel()
        pendingSave = nil
        guard let fileURL, text != savedText, (try? text.write(to: fileURL, atomically: true, encoding: .utf8)) != nil else { return }
        savedText = text
    }

    private func scheduleSave() {
        pendingSave?.cancel()
        pendingSave = Task {
            guard (try? await Task.sleep(for: saveDelay)) != nil else { return }
            saveNow()
        }
    }

    /// Narrower than the quick terminal, so both show when open together.
    static func place(in parent: CGRect, zoom: Double) -> CGRect {
        let width = min(560, parent.width - 36)
        let height = min(320 * zoom, parent.height - 36)
        let top = max((parent.height - height) * 0.3, 18)
        return CGRect(x: parent.midX - width / 2, y: parent.maxY - top - height, width: width, height: height)
    }
}

struct ScratchpadView: View {
    @Bindable var scratchpad: Scratchpad

    @Environment(\.zoom) private var zoom
    @AppStorage(TextZoom.storageKey) private var textZoom = 1.0

    var body: some View {
        VStack(spacing: 0) {
            header
                .gesture(WindowDragGesture())
                .allowsWindowActivationEvents(true)
            PlainTextEditor(text: $scratchpad.text, fontSize: TerminalSessions.baseFontSize * textZoom)
                .padding(.leading, 10)
                .padding(.vertical, 8)
        }
        .background(Palette.terminalBackground)
        .ignoresSafeArea()
    }

    private var header: some View {
        HStack(spacing: 10 * zoom) {
            Image(systemName: "note.text")
                .font(.system(size: 13 * zoom, weight: .semibold))
            Text("Scratchpad")
                .font(.system(size: 14 * zoom, weight: .semibold))
                .lineLimit(1)
            Spacer(minLength: 8)
            Text("Esc or ⇧⌘K to close")
                .font(.system(size: 11 * zoom, weight: .medium))
                .foregroundStyle(.white.opacity(0.5))
                .fixedSize()
        }
        .foregroundStyle(Palette.text)
        .padding(.horizontal, 16 * zoom)
        .padding(.vertical, 8 * zoom)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: .rect)
    }
}

#Preview {
    let scratchpad = Scratchpad(fileURL: nil)
    scratchpad.text = "docker compose logs -f api\nssh staging 'tail -f /var/log/app.log'"
    return ScratchpadView(scratchpad: scratchpad)
        .frame(width: 560, height: 320)
}

/// Plain text with every substitution off, so commands pasted in and copied out stay exactly as typed.
private struct PlainTextEditor: NSViewRepresentable {
    @Binding var text: String
    let fontSize: CGFloat

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSTextView.scrollableTextView()
        scrollView.drawsBackground = false
        let textView = scrollView.documentView as! NSTextView
        textView.delegate = context.coordinator
        textView.isRichText = false
        textView.importsGraphics = false
        textView.allowsUndo = true
        textView.drawsBackground = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isContinuousSpellCheckingEnabled = false
        textView.isAutomaticLinkDetectionEnabled = false
        textView.string = text
        textView.textColor = NSColor(Palette.text)
        textView.insertionPointColor = NSColor(Palette.text)
        DispatchQueue.main.async { textView.window?.makeFirstResponder(textView) }
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        let textView = scrollView.documentView as! NSTextView
        context.coordinator.text = $text
        if textView.string != text { textView.string = text }
        if textView.font?.pointSize != fontSize { textView.font = .monospacedSystemFont(ofSize: fontSize, weight: .regular) }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text)
    }

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate {
        var text: Binding<String>

        init(text: Binding<String>) {
            self.text = text
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            text.wrappedValue = textView.string
        }
    }
}
