import AppKit
import SwiftUI

/// ⌘L in Shoji, ⌃⌥L in the dog's Noren: a field that hands its text to the user's Hachi command (Settings › Shoji) and shows the reply.
@MainActor @Observable
final class AskHachi {
    enum Stage: Equatable {
        case typing, working
        /// Exit 0.
        case done(String)
        /// Anything else, `code` nil when it never ran to its end; the question stays to be changed.
        case notDone(String, code: Int32?)

        /// For VoiceOver, which the icons don't reach.
        var label: String {
            switch self {
            case .typing: ""
            case .working: "Looking"
            case .done: "Done"
            case .notDone(_, code: 3): "Nothing found"
            case .notDone: "Failed"
            }
        }
    }

    /// Kept when the field closes unsent.
    var text = "" {
        didSet {
            guard text != oldValue else { return }
            stage = .typing
            selected = nil
        }
    }
    private(set) var isOpen = false
    private(set) var stage = Stage.typing
    /// Empty until set in Settings.
    private(set) var command = ""
    private(set) var recent: [String]
    /// The highlighted recent question, listed after ↑ in an empty field.
    private(set) var selected: Int?
    /// Its window has the keyboard; ⌘L and ⌘W close it only then.
    var isKey: Bool { isOpen && hasKeyboard }
    private var hasKeyboard = false
    private(set) var focusRequest = 0
    /// Measured by the view; the window follows.
    var height: CGFloat = 0
    @ObservationIgnored private var run: HachiRun?
    @ObservationIgnored private var closing: Task<Void, Never>?
    /// Where the keyboard goes when it closes: Shoji's pane, or the dog's island folding up.
    @ObservationIgnored private let refocus: () -> Void
    @ObservationIgnored private let environment: [String: String]
    /// Nil keeps everything in memory (tests, previews).
    @ObservationIgnored private let defaults: UserDefaults?
    @ObservationIgnored private let timeout: Duration
    private static let recentKey = "askRecent"
    static let listLimit = 6

    init(refocus: @escaping () -> Void, environment: [String: String], defaults: UserDefaults?, timeout: Duration = .seconds(60)) {
        self.refocus = refocus
        self.environment = environment
        self.defaults = defaults
        self.timeout = timeout
        recent = defaults?.stringArray(forKey: Self.recentKey) ?? []
    }

    // MARK: Opening and closing

    /// Opens it, brings it back to the keyboard, or closes it when it already has the keyboard.
    func toggle() {
        guard isOpen else { return open() }
        if isKey { close() } else { focusRequest += 1 }
    }

    func open(command: String? = nil) {
        self.command = command ?? savedCommand ?? ""
        recent = savedRecent ?? recent
        stage = .typing
        selected = nil
        hasKeyboard = false
        height = 0
        isOpen = true
    }

    /// Stops a command still running.
    func close() {
        let hadKeyboard = isKey
        stop()
        if case .done = stage { text = "" }
        isOpen = false
        hasKeyboard = false
        if hadKeyboard { refocus() }
    }

    func keyChanged(_ isKey: Bool) {
        guard isOpen else { return }
        hasKeyboard = isKey
        // Settings may have changed it meanwhile.
        if isKey, let savedCommand { command = savedCommand }
        // Like Spotlight, a click elsewhere in Shoji puts it away, but never stops a command; another app in front doesn't.
        if !isKey, stage != .working, NSApp.isActive { close() }
    }

    /// Shoji and the dog each ask and the list is one; a process's defaults can lag the other's write unless asked to catch up.
    private var savedRecent: [String]? {
        defaults?.synchronize()
        return defaults?.stringArray(forKey: Self.recentKey)
    }

    private var savedCommand: String? {
        defaults.map { ($0.string(forKey: ShojiOptions.hachiCommand) ?? "").trimmingCharacters(in: .whitespaces) }
    }

    // MARK: Asking

    var suggestions: [String] {
        selected == nil ? [] : Array(recent.prefix(Self.listLimit))
    }

    func send(_ suggestion: String? = nil) {
        let question = Self.cleaned(suggestion ?? selected.map { suggestions[$0] } ?? text)
        guard !command.isEmpty, !question.isEmpty, run == nil else { return NSSound.beep() }
        text = question
        recent = Array(([question] + (savedRecent ?? recent).filter { $0 != question }).prefix(20))
        defaults?.set(recent, forKey: Self.recentKey)
        selected = nil
        closing?.cancel()
        stage = .working
        announce()
        do {
            run = try HachiRun(command: command, question: question, environment: environment, timeout: timeout) { [weak self] in self?.finished($0, $1) }
        } catch {
            finished(nil, error.localizedDescription)
        }
    }

    private func finished(_ code: Int32?, _ output: String) {
        run = nil
        let reply = Self.cleaned(output)
        guard code == 0 else {
            stage = .notDone(reply.isEmpty ? "The command ended with code \(code ?? -1) and no message." : reply, code: code)
            return announce()
        }
        stage = .done(reply.isEmpty ? "Done" : reply)
        announce()
        // A longer reply is one to read; it stays until closed.
        guard reply.count <= 160, !reply.contains("\n") else { return }
        closing = Task {
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled { close() }
        }
    }

    private func stop() {
        closing?.cancel()
        run?.stop()
        run = nil
    }

    private func announce() {
        switch stage {
        case .done(let reply), .notDone(let reply, _): AccessibilityNotification.Announcement("\(stage.label): \(reply)").post()
        case .working: AccessibilityNotification.Announcement(stage.label).post()
        case .typing: break
        }
    }

    /// Keys in its window before the content sees them, `plain` when unmodified; true takes the key.
    func key(_ key: String, plain: Bool) -> Bool {
        switch key {
        case "\u{1b}" where plain && stage == .working:
            stop()
            stage = .typing
        case "\u{1b}" where plain:
            close()
        // ⇧Return and ⌥Return stay the editor's own: a new line.
        case "\r" where plain, "\u{3}":
            if case .done = stage { close() } else if stage != .working { send() }
        // Arrows always carry the function modifier, so `plain` says nothing.
        case "\u{f700}" where selected != nil:
            select(max((selected ?? 0) - 1, 0))
        case "\u{f701}" where selected != nil:
            select(min((selected ?? 0) + 1, suggestions.count - 1))
        case "\u{f700}" where text.isEmpty && !recent.isEmpty:
            select(0)
        case "\t" where plain && selected != nil:
            text = suggestions[selected ?? 0]
        default:
            return false
        }
        return true
    }

    private func select(_ index: Int) {
        selected = index
        // The keyboard stays in the field, so VoiceOver wouldn't notice.
        AccessibilityNotification.Announcement(suggestions[index]).post()
    }

    /// Only Markdown's `code` marks: the rest of it would eat characters of file names (`__init__.py`).
    static func styled(_ reply: String) -> AttributedString {
        let parts = reply.components(separatedBy: "`")
        guard parts.count > 1, !parts.count.isMultiple(of: 2) else { return AttributedString(reply) }
        var styled = AttributedString()
        for (index, part) in parts.enumerated() {
            var piece = AttributedString(part)
            if !index.isMultiple(of: 2) { piece.inlinePresentationIntent = .code }
            styled += piece
        }
        return styled
    }

    /// One kind of line break, no other control characters.
    static func cleaned(_ text: String) -> String {
        let lines = text.replacing("\r\n", with: "\n").replacing("\r", with: "\n")
        let kept = lines.unicodeScalars.filter { $0 == "\n" || $0 == "\t" || $0.properties.generalCategory != .control }
        return String(String.UnicodeScalarView(kept)).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: Window

    /// A quarter down, like Spotlight's.
    func place(in parent: CGRect, zoom: Double) -> CGRect {
        let width = min(680 * zoom, parent.width - 36)
        let height = min(max(height, 58 * zoom), parent.height - 36)
        let top = min(parent.height * 0.24, parent.height - height - 18)
        return CGRect(x: parent.midX - width / 2, y: parent.maxY - top - height, width: width, height: height)
    }
}

/// One run of the Hachi command: the question is its last argument, never part of the shell's text.
@MainActor
final class HachiRun {
    private let process = Process()
    private var timer: Task<Void, Never>?
    private var finished: ((Int32?, String) -> Void)?

    /// `finished` gets the exit code, nil after the timeout, and stdout, or stderr when that is empty.
    init(command: String, question: String, environment: [String: String], timeout: Duration, finished: @escaping (Int32?, String) -> Void) throws {
        self.finished = finished
        // Files, not pipes: something the command leaves running could hold a pipe open.
        let folder = FileManager.default.temporaryDirectory.appending(path: "hachi-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let outputs = ["out", "err"].map { folder.appending(path: $0) }
        for url in outputs { try Data().write(to: url) }
        process.executableURL = URL(filePath: "/bin/zsh")
        // A login shell for the user's PATH; the command is a line of theirs, so `~` and arguments work.
        process.arguments = ["-l", "-c", "\(command) \"$1\"", "hachi", question]
        var environment = environment
        // Where `claude` and Homebrew's tools live; an app's own PATH lacks both.
        environment["PATH"] = [environment["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin", "\(NSHomeDirectory())/.local/bin", "/opt/homebrew/bin", "/usr/local/bin"].joined(separator: ":")
        process.environment = environment
        process.currentDirectoryURL = URL(filePath: NSHomeDirectory())
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = try FileHandle(forWritingTo: outputs[0])
        process.standardError = try FileHandle(forWritingTo: outputs[1])
        process.terminationHandler = { [weak self] process in
            let texts = outputs.map { ((try? Data(contentsOf: $0)).map { String(decoding: $0, as: UTF8.self) } ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
            try? FileManager.default.removeItem(at: folder)
            let code = process.terminationStatus
            Task { @MainActor in self?.end(code, texts[0].isEmpty ? texts[1] : texts[0]) }
        }
        do { try process.run() } catch {
            try? FileManager.default.removeItem(at: folder)
            throw error
        }
        timer = Task { [weak self] in
            try? await Task.sleep(for: timeout)
            guard !Task.isCancelled, let self else { return }
            terminate()
            end(nil, "No answer in \(timeout.formatted(.units(allowed: [.seconds], width: .wide))), so it was stopped.")
        }
    }

    func stop() {
        finished = nil
        timer?.cancel()
        terminate()
    }

    private func end(_ code: Int32?, _ output: String) {
        timer?.cancel()
        let finished = finished
        self.finished = nil
        finished?(code, output)
    }

    /// Its children too: a script waiting on `claude` would leave it running.
    private func terminate() {
        guard process.isRunning else { return }
        let pid = process.processIdentifier
        let target = getpgid(pid) == pid ? -pid : pid
        kill(target, SIGTERM)
        Task {
            try? await Task.sleep(for: .seconds(5))
            if process.isRunning { kill(target, SIGKILL) }
        }
    }
}
