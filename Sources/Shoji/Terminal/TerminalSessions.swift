import Foundation
import Observation

/// Owns one live terminal per thread, kept alive while panes come and go, and turns
/// terminal callbacks into status events.
@MainActor @Observable
final class TerminalSessions {
    static let baseFontSize: CGFloat = 13

    private(set) var backends: [UUID: any TerminalBackend] = [:]
    /// The ⌘K quick terminal, or mdv reading a file, while it's open.
    private(set) var popup: Popup?
    /// `mdv` is on the login shell's PATH (Settings › Shoji › Read Markdown with mdv).
    var markdownReaderFound = false
    /// The global text level (⌘+ / ⌘−); threads offset from it.
    @ObservationIgnored var textZoom = 1.0 {
        didSet { applyTextSizes() }
    }
    @ObservationIgnored private let store: ThreadStore
    @ObservationIgnored private let context: LaunchContext
    @ObservationIgnored private let makeBackend: () -> any TerminalBackend

    init(store: ThreadStore, context: LaunchContext, makeBackend: @escaping () -> any TerminalBackend = { SwiftTermBackend() }) {
        self.store = store
        self.context = context
        self.makeBackend = makeBackend
    }

    func terminal(for id: UUID) -> (any TerminalBackend)? {
        backends[id]
    }

    /// Starts a terminal for every new thread and stops the ones whose thread was closed.
    func sync() {
        let ids = Set(store.threads.map(\.id))
        for (id, backend) in backends where !ids.contains(id) {
            backend.terminate()
            backends[id] = nil
        }
        for thread in store.threads where backends[thread.id] == nil {
            start(thread)
        }
    }

    /// Replaces the thread's terminal with a fresh launch (a Claude thread resumes its session).
    func restart(_ id: UUID) {
        guard let thread = store.thread(id) else { return }
        backends.removeValue(forKey: id)?.terminate()
        start(thread)
        // The old view took the keyboard with it.
        if store.focusedPaneId == id { store.refocus() }
    }

    /// Stops agents unused for `ThreadStore.sleepAfter` by relaunching their threads, which leaves each resume at the prompt.
    func putForgottenAgentsToSleep() {
        for id in store.putForgottenAgentsToSleep() { restart(id) }
    }

    private func start(_ thread: ShojiThread, asking prompt: String? = nil) {
        let backend = makeBackend()
        connect(backend, to: thread.id)
        backend.setFontSize(fontSize(steps: thread.textSteps))
        backends[thread.id] = backend
        backend.start(prompt.map { thread.launch(asking: $0, in: context) } ?? thread.launch(in: context))
        store.apply(StatusEvent(threadId: thread.id, signal: .launched))
        // No integration to report it.
        if let prompt, context.zsh == nil {
            store.apply(StatusEvent(threadId: thread.id, signal: .commandStarted(ShojiThread.askCommand(prompt))))
        }
    }

    /// The Ask box's chat: Claude in `folder`, already asked.
    func ask(_ prompt: String, in folder: String) {
        let id = store.openAsk(in: folder)
        if let thread = store.thread(id) { start(thread, asking: prompt) }
    }

    func applyTextSizes() {
        for (id, backend) in backends { backend.setFontSize(fontSize(steps: store.thread(id)?.textSteps)) }
        popup?.backend.setFontSize(fontSize(steps: nil))
    }

    /// Half-point steps keep terminal cells on whole pixels at 2x.
    func fontSize(steps: Int?) -> CGFloat {
        (Self.baseFontSize * TextZoom.level(textZoom, steps: steps ?? 0) * 2).rounded() / 2
    }

    private func connect(_ backend: any TerminalBackend, to id: UUID) {
        // A restarted thread's old process still reports its exit; only the current backend speaks for the thread.
        backend.onEvent = { [weak self, weak backend] event in
            guard let self, let backend, self.backends[id] === backend else { return }
            self.handle(event, from: id)
        }
        backend.onOpenLink = { [weak self] link in
            guard let self, let folder = self.store.thread(id)?.folder else { return false }
            return self.readMarkdown(link, in: folder)
        }
    }

    // MARK: Quick terminal (⌘K)

    /// Not a thread unless closed while running something.
    struct Popup {
        /// Its id is the shell's `SHOJI_THREAD_ID` from the start, so hooks line up once it's adopted.
        var thread: ShojiThread
        let backend: any TerminalBackend
        var running: String?
        /// Its window has the keyboard; ⌘K and ⌘W act on it only then.
        var isKey = false
        var reader: Reader?
    }

    /// mdv on one file. A short file prints and mdv exits; a long one waits in its pager.
    struct Reader {
        var file: String
        /// A key reached mdv's pager, so its exit was `q`: the window goes with it.
        var keyed = false
        /// It exited untouched: the window stays on the printed file until q or Esc.
        var finished = false
    }

    /// Opens it, brings it back to the keyboard, or closes it when it already has the keyboard.
    func togglePopup() {
        guard let popup else { return openPopup() }
        if popup.isKey { closePopup() } else { popup.backend.focus() }
    }

    func popupKeyChanged(_ isKey: Bool) {
        popup?.isKey = isKey
    }

    /// Keys in its window, `plain` when unmodified. Esc closes it only while nothing runs under its shell (a command,
    /// a TUI, fzf), else the key is theirs; a finished reader closes on q too. Any key reaching a live reader marks it keyed.
    func popupKey(_ key: String, plain: Bool) -> Bool {
        guard let popup else { return false }
        if let reader = popup.reader {
            if reader.finished, plain, key == "q" || key == "\u{1b}" {
                closePopup()
                return true
            }
            if !reader.finished { self.popup?.reader?.keyed = true }
        }
        guard plain, key == "\u{1b}", popup.running == nil, !popup.backend.hasChildProcesses else { return false }
        closePopup()
        return true
    }

    /// ⌘-click on a Markdown file: mdv reads it in the popup's window when Settings › Shoji › Read Markdown with mdv is on.
    func readMarkdown(_ link: String, in folder: String) -> Bool {
        guard markdownReaderFound, UserDefaults.standard.bool(forKey: ShojiOptions.readsMarkdown),
              let path = Self.markdownPath(for: link, in: folder)
        else { return false }
        openReader(path)
        return true
    }

    /// The file a clicked link names, if it's Markdown that exists; SwiftTerm leaves relative paths to the app's own folder.
    static func markdownPath(for link: String, in folder: String) -> String? {
        var path = link
        // Not `URL(string:)` alone: it reads "notes.md:12" as scheme "notes.md".
        if link.hasPrefix("file:") {
            guard let url = URL(string: link) else { return nil }
            path = url.path(percentEncoded: false)
        } else if link.contains("://") || link.hasPrefix("mailto:") {
            return nil
        }
        path = (path as NSString).expandingTildeInPath
        if !path.hasPrefix("/") {
            path = ((folder as NSString).expandingTildeInPath as NSString).appendingPathComponent(path)
        }
        // "notes.md:12" from a compiler or grep.
        if !FileManager.default.fileExists(atPath: path), let location = path.range(of: #":[0-9]+(:[0-9]+)?$"#, options: .regularExpression) {
            path.removeSubrange(location)
        }
        guard ["md", "markdown"].contains((path as NSString).pathExtension.lowercased()),
              FileManager.default.fileExists(atPath: path)
        else { return nil }
        return (path as NSString).standardizingPath
    }

    /// Takes the popup's place; a quick terminal running something becomes a thread first, as on close.
    func openReader(_ path: String) {
        // No pane refocus in between: it would race the reader's window for the keyboard.
        closePopup(refocus: false)
        let thread = ShojiThread(folder: (path as NSString).deletingLastPathComponent)
        let backend = makeBackend()
        backend.onEvent = { [weak self, weak backend] event in
            guard let self, let backend, self.popup?.backend === backend else { return }
            self.handlePopup(event)
        }
        backend.setFontSize(fontSize(steps: nil))
        popup = Popup(thread: thread, backend: backend, reader: Reader(file: (path as NSString).lastPathComponent))
        backend.start(thread.launch(running: "mdv -images always -- \(path.shellQuoted)", in: context))
    }

    /// Asks the login shell once, in the background, so Settings knows whether mdv is there.
    func lookForMarkdownReader() {
        let context = context
        Task {
            markdownReaderFound = await Task.detached { context.finds("mdv") }.value
            OptionsBridge.publish(ShojiOptions.markdownReaderFound, markdownReaderFound)
        }
    }

    func openPopup() {
        guard popup == nil else { return }
        let thread = ShojiThread(folder: store.focusedThreadId.flatMap(store.thread)?.folder ?? "~")
        let backend = makeBackend()
        backend.onEvent = { [weak self, weak backend] event in
            guard let self, let backend, self.popup?.backend === backend else { return }
            self.handlePopup(event)
        }
        backend.onOpenLink = { [weak self] link in
            guard let self, let folder = self.popup?.thread.folder else { return false }
            return self.readMarkdown(link, in: folder)
        }
        backend.setFontSize(fontSize(steps: nil))
        popup = Popup(thread: thread, backend: backend)
        backend.start(thread.launch(in: context))
    }

    /// An idle shell ends; one running a command becomes a thread, so closing never stops anything.
    func closePopup(refocus: Bool = true) {
        guard let popup else { return }
        self.popup = nil
        if let running = popup.running {
            connect(popup.backend, to: popup.thread.id)
            backends[popup.thread.id] = popup.backend
            store.adopt(popup.thread, running: running)
        } else {
            popup.backend.terminate()
        }
        // Only when it had the keyboard: a shell ending on its own mustn't pull typing out of the scratchpad or a pane.
        if refocus, popup.isKey { store.refocus() }
    }

    private func handlePopup(_ event: TerminalEvent) {
        switch event {
        case .commandStarted(let line): popup?.running = line
        case .commandFinished: popup?.running = nil
        case .directory(let path): popup?.thread.folder = (path as NSString).abbreviatingWithTildeInPath
        case .exited:
            popup?.running = nil
            if let reader = popup?.reader, !reader.keyed {
                popup?.reader?.finished = true
            } else {
                closePopup()
            }
        case .focused, .input, .bell, .title, .hook: break
        }
    }

    private func handle(_ event: TerminalEvent, from id: UUID) {
        let signal: StatusEvent.Signal
        switch event {
        case .focused:
            store.focus(id)
            return
        case .input: signal = .userInput
        case .bell: signal = .bell
        case .title(let title): signal = .title(title)
        case .commandStarted(let line): signal = .commandStarted(line)
        case .commandFinished(let code): signal = .commandFinished(code: code)
        case .directory(let path): signal = .directory(path)
        case .exited(let code): signal = .exited(code: code)
        case .hook(let agent, let payload):
            guard var hook = StatusEvent.Signal(hookPayload: payload) else { return }
            // Its session lives in the container; resuming it on the Mac would start the wrong one.
            if case .working(_, let step) = hook { hook = .working(sessionId: nil, step: step) }
            store.apply(StatusEvent(threadId: id, signal: hook, agent: agent))
            return
        }
        store.apply(StatusEvent(threadId: id, signal: signal))
    }
}
