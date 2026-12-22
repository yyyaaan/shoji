import AppKit
import SwiftUI

/// ⌘L: a Spotlight-like field whose question starts Claude in the Ask folder, then the window of that chat. The chat itself
/// is a thread of the store's (`ThreadStore.askId`).
@MainActor @Observable
final class AskBox {
    enum Folder: Equatable {
        case unset, missing(String), ready(String)
    }

    struct Suggestion: Equatable, Identifiable {
        enum Kind { case skill, recent, typed }
        let text: String
        var detail: String?
        var kind = Kind.recent
        var id: String { text }
    }

    /// Kept when the field closes unsent.
    var text = "" {
        didSet {
            guard text != oldValue else { return }
            showsRecent = false
            selected = firstChoice
        }
    }
    private(set) var showsField = false
    private(set) var folder = Folder.unset
    /// What the chat on screen was asked; its window's title.
    private(set) var question = ""
    /// The highlighted suggestion, which Return sends; nil sends what's typed.
    private(set) var selected: Int?
    private(set) var recent: [String]
    /// Its window has the keyboard; ⌘L and ⌘W close it only then.
    var isKey: Bool { isOpen && hasKeyboard }
    private var hasKeyboard = false
    private(set) var focusRequest = 0
    /// The field and its list, measured by the view; the window follows.
    var fieldHeight: CGFloat = 0
    private var skills: [Suggestion] = []
    /// ↑ in an empty field.
    private var showsRecent = false
    @ObservationIgnored private var isChoosing = false
    @ObservationIgnored private let store: ThreadStore
    @ObservationIgnored private let sessions: TerminalSessions
    /// Nil keeps everything in memory (tests, previews).
    @ObservationIgnored private let defaults: UserDefaults?
    private static let recentKey = "askRecent"
    static let listLimit = 6

    init(store: ThreadStore, sessions: TerminalSessions, defaults: UserDefaults?) {
        self.store = store
        self.sessions = sessions
        self.defaults = defaults
        recent = defaults?.stringArray(forKey: Self.recentKey) ?? []
    }

    var showsChat: Bool { store.askId != nil }
    var isOpen: Bool { showsField || showsChat }

    // MARK: Opening and closing

    /// ⌘L: opens the field, brings the box back to the keyboard, or closes it when it already has the keyboard.
    func toggle() {
        guard isOpen else { return openField() }
        if isKey { close() } else { focusRequest += 1 }
    }

    func openField(in folder: Folder? = nil) {
        load(folder ?? Self.folder(at: defaults?.string(forKey: ShojiOptions.askFolder)))
        if !showsField { hasKeyboard = false }
        showsField = true
    }

    private func load(_ folder: Folder) {
        self.folder = folder
        skills = if case .ready(let path) = folder { AskSkills.load(folder: path) } else { [] }
        showsRecent = false
        selected = firstChoice
    }

    func close() {
        let hadKeyboard = isKey
        hasKeyboard = false
        if showsChat {
            store.closeAsk()
            sessions.sync()
        } else {
            showsField = false
        }
        if hadKeyboard { store.refocus() }
    }

    /// Keep as Thread: onto the shelf and into a pane.
    func keep() {
        guard let id = store.askId else { return }
        hasKeyboard = false
        store.keepAsk()
        store.open(id)
    }

    func keyChanged(_ isKey: Bool) {
        guard isOpen else { return }
        hasKeyboard = isKey
        // Settings may have changed it meanwhile.
        if isKey, showsField, let defaults {
            let current = Self.folder(at: defaults.string(forKey: ShojiOptions.askFolder))
            if current != folder { load(current) }
        }
        store.askIsKey = isKey && showsChat
        // Like Spotlight, a click elsewhere in Shoji puts the field away; another app in front (to copy something) doesn't.
        if !isKey, !showsChat, !isChoosing, NSApp.isActive { close() }
    }

    // MARK: Asking

    /// The list under the field: skills while a `/name` is typed, recent questions after ↑ in an empty field.
    var suggestions: [Suggestion] {
        if showsRecent, text.isEmpty { return recent.prefix(Self.listLimit).map { Suggestion(text: $0) } }
        guard case .ready = folder, text.hasPrefix("/"), !text.contains(where: \.isWhitespace) else { return [] }
        let typed = text.dropFirst().lowercased()
        let name = { (skill: Suggestion) in skill.text.dropFirst().lowercased() }
        let exact = skills.filter { name($0) == typed }
        let starting = exact + skills.filter { name($0) != typed && name($0).hasPrefix(typed) }
        let containing = skills.filter { !starting.contains($0) && name($0).contains(typed) }
        let found = Array((starting + containing).prefix(Self.listLimit))
        // Claude's own commands and its plugins' aren't among the skills, so `/review` must stay sendable beside `/review-prs`.
        let needsTyped = exact.isEmpty && !typed.isEmpty && !found.isEmpty
        return found + (needsTyped ? [Suggestion(text: text, detail: "Send as typed", kind: .typed)] : [])
    }

    /// Only a skill whose name starts with what's typed; a bare `/` picks nothing.
    private var firstChoice: Int? {
        text.count > 1 && suggestions.first?.text.lowercased().hasPrefix(text.lowercased()) == true ? 0 : nil
    }

    private func select(_ index: Int) {
        selected = index
        // The keyboard stays in the field, so VoiceOver wouldn't notice.
        AccessibilityNotification.Announcement(suggestions[index].text).post()
    }

    /// Return sends the highlighted suggestion, else what's typed.
    func send(_ suggestion: Suggestion? = nil) {
        let list = suggestions
        let picked = suggestion ?? selected.flatMap { list.indices.contains($0) ? list[$0] : nil }
        let prompt = Self.cleaned(picked?.text ?? text)
        guard case .ready(let path) = folder, !prompt.isEmpty, prompt != "/", !showsChat else { return NSSound.beep() }
        guard case .ready = Self.folder(at: path) else { return folder = .missing(path) }
        recent = Array(([prompt] + recent.filter { $0 != prompt }).prefix(20))
        defaults?.set(recent, forKey: Self.recentKey)
        question = prompt
        text = ""
        showsField = false
        sessions.ask(prompt, in: path)
        store.askIsKey = isKey
    }

    /// Keys in its window before the content sees them, `plain` when unmodified; true takes the key.
    func key(_ key: String, plain: Bool) -> Bool {
        if showsChat {
            // Claude's own while it runs.
            guard plain, key == "\u{1b}", store.askHasEnded else { return false }
            close()
            return true
        }
        let list = suggestions
        switch key {
        case "\u{1b}" where plain:
            close()
        // ⇧Return and ⌥Return stay the editor's own: a new line.
        case "\r" where plain, "\u{3}":
            send()
        case "\t" where plain && !list.isEmpty:
            let pick = list[selected ?? 0]
            text = pick.text + (pick.kind == .skill ? " " : "")
        // Arrows always carry the function modifier, so `plain` says nothing.
        case "\u{f700}" where !list.isEmpty:
            select(max((selected ?? 0) - 1, 0))
        case "\u{f701}" where !list.isEmpty:
            select(min((selected ?? -1) + 1, list.count - 1))
        case "\u{f700}" where text.isEmpty && !recent.isEmpty:
            showsRecent = true
            select(0)
        default:
            return false
        }
        return true
    }

    /// Only text reaches the command line: one kind of line break, no other control characters.
    static func cleaned(_ text: String) -> String {
        let lines = text.replacing("\r\n", with: "\n").replacing("\r", with: "\n")
        let kept = lines.unicodeScalars.filter { $0 == "\n" || $0 == "\t" || $0.properties.generalCategory != .control }
        return String(String.UnicodeScalarView(kept)).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: Folder

    static func folder(at saved: String?) -> Folder {
        guard let saved, !saved.isEmpty else { return .unset }
        var isDirectory: ObjCBool = false
        let exists = FileManager.default.fileExists(atPath: (saved as NSString).expandingTildeInPath, isDirectory: &isDirectory)
        return exists && isDirectory.boolValue ? .ready(saved) : .missing(saved)
    }

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.message = "Claude answers from this folder and reads its CLAUDE.md. Best a folder of its own."
        panel.prompt = "Choose"
        isChoosing = true
        let answer = panel.runModal()
        if answer == .OK, let url = panel.url {
            let path = ((url.path(percentEncoded: false) as NSString).standardizingPath as NSString).abbreviatingWithTildeInPath
            defaults?.set(path, forKey: ShojiOptions.askFolder)
            openField(in: Self.folder(at: path))
        }
        focusRequest += 1
        // Key changes arrive a turn later.
        Task { isChoosing = false }
    }

    // MARK: Window

    /// The field a quarter down like Spotlight's; the chat grows from it, wider and a little higher.
    func place(in parent: CGRect, zoom: Double) -> CGRect {
        let width = min((showsChat ? 780 : 680) * zoom, parent.width - 36)
        let height = min(showsChat ? 460 * zoom : max(fieldHeight, 58 * zoom), parent.height - 36)
        let top = min(parent.height * (showsChat ? 0.15 : 0.24), parent.height - height - 18)
        return CGRect(x: parent.midX - width / 2, y: parent.maxY - top - height, width: width, height: height)
    }
}

/// The skills and commands Claude Code would offer in a folder: the folder's own, then the user's. Only read.
enum AskSkills {
    static func load(folder: String, home: String = NSHomeDirectory()) -> [AskBox.Suggestion] {
        var found: [AskBox.Suggestion] = []
        for root in [(folder as NSString).expandingTildeInPath, home] {
            let claude = URL(filePath: root, directoryHint: .isDirectory).appending(path: ".claude")
            let skills = names(in: claude.appending(path: "skills")).map { ($0, claude.appending(path: "skills/\($0)/SKILL.md")) }
            let commands = names(in: claude.appending(path: "commands")).filter { $0.hasSuffix(".md") }
                .map { (String($0.dropLast(3)), claude.appending(path: "commands/\($0)")) }
            for (name, file) in skills + commands where !found.contains(where: { $0.text == "/\(name)" }) {
                guard let text = try? String(contentsOf: file, encoding: .utf8) else { continue }
                let fields = frontmatter(text)
                if fields["user-invocable"] != "false" { found.append(.init(text: "/\(name)", detail: fields["description"], kind: .skill)) }
            }
        }
        return found
    }

    private static func names(in folder: URL) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false))) ?? [])
            .filter { !$0.hasPrefix(".") }.sorted()
    }

    /// Top-level `key: value` lines, enough for a description; a folded value (`>`, `|`) gives its first line.
    static func frontmatter(_ text: String) -> [String: String] {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .init(charactersIn: "\r")) }
        guard lines.first == "---" else { return [:] }
        var fields: [String: String] = [:]
        var folded: String?
        for line in lines.dropFirst() {
            if line == "---" { break }
            if line.first?.isWhitespace == true {
                if let key = folded { fields[key] = line.trimmingCharacters(in: .whitespaces) }
                folded = nil
                continue
            }
            folded = nil
            guard let colon = line.firstIndex(of: ":") else { continue }
            let key = String(line[..<colon])
            let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            if value.isEmpty || value.hasPrefix(">") || value.hasPrefix("|") {
                folded = key
            } else {
                fields[key] = value.trimmingCharacters(in: .init(charactersIn: "\"'"))
            }
        }
        return fields
    }
}
