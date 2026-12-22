import Foundation
import Testing
@testable import Shoji

@MainActor
struct AskBoxTests {
    private let mine = ShojiThread(title: "mine", folder: "/tmp")
    private let store: ThreadStore
    private let sessions: TerminalSessions
    private let terminals = TerminalSessionsTests.Terminals()
    private let box: AskBox

    init() {
        store = ThreadStore(threads: [mine], layout: PaneLayout(.single, [mine.id]))
        let context = LaunchContext(shell: "/bin/zsh", socketPath: "/tmp/s.sock", hookScript: nil, zsh: .init(dotDir: "/zsh", script: "/shoji.zsh"), environment: [:])
        sessions = TerminalSessions(store: store, context: context) { [terminals] in terminals.make() }
        box = AskBox(store: store, sessions: sessions, defaults: nil)
        sessions.sync()
        store.focus(mine.id)
    }

    /// Asks and gets Claude running, as the integration reports it.
    private func ask(_ text: String) throws -> (UUID, TerminalSessionsTests.FakeBackend) {
        box.openField(in: .ready("/tmp"))
        box.keyChanged(true)
        box.text = text
        #expect(box.key("\r", plain: true))
        let id = try #require(store.askId), terminal = try #require(terminals.made.last)
        terminal.onEvent?(.directory("/tmp"))
        terminal.onEvent?(.commandStarted(ShojiThread.askCommand(text)))
        return (id, terminal)
    }

    @Test func aQuestionStartsClaudeOffTheShelf() throws {
        let (id, terminal) = try ask("What needs me?")
        #expect(terminal.launches.first?.environment["SHOJI_RESUME"] == "claude -- 'What needs me?'")
        #expect(terminal.launches.first?.directory == "/tmp")
        #expect(box.question == "What needs me?" && box.text.isEmpty && box.showsChat && !box.showsField)
        #expect(store.shelfOrder.map(\.id) == [mine.id] && store.layout.panes == [mine.id])
        sessions.sync()
        #expect(terminals.made.count == 2)

        // Last in the file whatever the shelf does, for a relaunch.
        store.newThread()
        let chat = try #require(store.thread(id)), last = try #require(store.shelfOrder.last)
        #expect(last.id != mine.id && (chat.group, chat.order) > (last.group, last.order))
        store.close(last.id)
        store.open(mine.id)
        store.focus(mine.id)

        // Its focus is its own window's, not a pane's, and Esc is Claude's.
        terminal.onEvent?(.focused)
        #expect(store.focusedThreadId == mine.id)
        #expect(!box.key("\u{1b}", plain: true) && store.askId == id)

        // It counts among what wants you; going there brings its window forward.
        store.askIsKey = false
        store.send(.needsYou(message: "Allow Bash"), to: id)
        #expect(store.wantingYou.map(\.id) == [id] && store.busyThreads.map(\.id) == [id])
        let request = store.askFocusRequest
        store.openNextNeedingYou()
        #expect(store.askFocusRequest == request + 1 && store.layout.panes == [mine.id])
        // From the chat, ⌘J goes on to the next one.
        store.askIsKey = true
        store.send(.needsYou(message: "Allow Bash"), to: mine.id)
        store.send(.needsYou(message: "Allow Bash"), to: id)
        store.openNextNeedingYou()
        #expect(store.askFocusRequest == request + 1 && store.focusRequest == mine.id)
    }

    @Test func closingKeepsWorkAndEndsAnAnsweredChat() throws {
        // The shell is up but Claude's command line hasn't run yet: neither Esc nor closing loses it.
        box.openField(in: .ready("/tmp"))
        box.text = "one two"
        box.send()
        let unstarted = try #require(store.askId)
        terminals.made.last?.onEvent?(.directory("/tmp"))
        #expect(!box.key("\u{1b}", plain: true))
        box.close()
        #expect(store.shelfOrder.map(\.id) == [mine.id, unstarted])
        store.close(unstarted)

        // Before Claude's first hook, and while it works, closing keeps it: a card after yours, without a pane.
        let (early, earlyTerminal) = try ask("one two")
        box.toggle()
        #expect(!box.isOpen && !earlyTerminal.terminated)
        #expect(store.shelfOrder.map(\.id) == [mine.id, early] && store.layout.panes == [mine.id])
        #expect(store.focusRequest == mine.id)
        store.close(early)

        // Answered: it ends, and ⇧⌘T brings the conversation back.
        let (answered, terminal) = try ask("one two")
        store.send(.working(sessionId: "s1"), to: answered)
        store.send(.finished, to: answered)
        #expect(store.wantingYou.isEmpty)
        box.toggle()
        #expect(terminal.terminated && store.thread(answered) == nil && store.shelfOrder.map(\.id) == [mine.id])
        store.reopenClosed()
        #expect(store.thread(answered)?.resumeId == "s1")
        #expect(store.shelfOrder.map(\.id) == [mine.id, answered])
    }

    @Test func keepAsThreadOpensItInAPane() throws {
        let (id, terminal) = try ask("one two")
        box.keep()
        #expect(!box.isOpen && !box.isKey && !terminal.terminated)
        #expect(store.shelfOrder.map(\.id) == [mine.id, id])
        #expect(store.layout.panes == [id] && store.focusRequest == id)
    }

    @Test func quittingClaudeClosesItOnceItHasAnswered() throws {
        // Never got going (a no to trusting the folder): the window stays to show why, and Esc closes it.
        let (refused, _) = try ask("one two")
        store.send(.commandFinished(code: 1), to: refused)
        #expect(box.showsChat && box.key("\u{1b}", plain: true) && !box.isOpen)
        #expect(store.thread(refused) == nil && !store.canReopenClosed)

        // A crash keeps its error on screen too.
        let (crashed, _) = try ask("one two")
        store.send(.working(sessionId: "s0"), to: crashed)
        store.send(.commandFinished(code: 1), to: crashed)
        #expect(box.showsChat && box.key("\u{1b}", plain: true) && !box.isOpen)

        let (quit, _) = try ask("one two")
        store.send(.working(sessionId: "s1"), to: quit)
        store.send(.finished, to: quit)
        store.send(.commandFinished(code: 0), to: quit)
        #expect(!box.isOpen && !box.isKey && store.thread(quit) == nil)
        #expect(store.focusRequest == mine.id)
    }

    @Test func theFieldKeepsUnsentTextAndListsSkillsAndRecentQuestions() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "ask-\(UUID())")
        defer { try? FileManager.default.removeItem(at: folder) }
        func write(_ path: String, _ text: String) throws {
            let url = folder.appending(path: path)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try text.write(to: url, atomically: true, encoding: .utf8)
        }
        try write("ask/.claude/skills/standup/SKILL.md", "---\nname: standup\ndescription: \"What I did\"\n---\nBody: x")
        try write("ask/.claude/skills/hidden/SKILL.md", "---\nuser-invocable: false\n---\n")
        try write("ask/.claude/commands/week.md", "Plan the week")
        try write("home/.claude/skills/standup/SKILL.md", "---\ndescription: the user's\n---\n")
        try write("home/.claude/skills/understand/SKILL.md", "---\ndescription: >-\n  Folded text\n  goes on\n---\n")
        let skills = AskSkills.load(folder: folder.appending(path: "ask").path, home: folder.appending(path: "home").path)
        #expect(skills.map(\.text) == ["/standup", "/week", "/understand"])
        #expect(skills.map(\.detail) == ["What I did", nil, "Folded text"])

        box.openField(in: .ready(folder.appending(path: "ask").path))
        box.keyChanged(true)
        #expect(box.suggestions.isEmpty)
        box.text = "/STAN"
        #expect(box.suggestions.first?.text == "/standup" && box.selected == 0)
        // What's typed stays sendable as it is, and neither a bare slash nor a name's middle picks a skill.
        #expect(box.suggestions.last == .init(text: "/STAN", detail: "Send as typed", kind: .typed))
        box.text = "/"
        #expect(box.suggestions.first?.text == "/standup" && box.selected == nil)
        box.send()
        #expect(store.askId == nil && box.text == "/")
        box.text = "/tandu"
        #expect(box.suggestions.first?.text == "/standup" && box.selected == nil)
        box.text = "/STAN"
        #expect(box.key("\t", plain: true) && box.text == "/standup " && box.suggestions.isEmpty)
        #expect(box.key("\u{1b}", plain: true) && !box.isOpen)
        box.openField(in: .ready(folder.appending(path: "ask").path))
        box.keyChanged(true)
        #expect(box.text == "/standup ")

        // Return sends the highlighted skill; the question is then a recent one.
        box.text = "/stand"
        #expect(box.key("\r", plain: true) && box.question == "/standup")
        #expect(terminals.made.last?.launches.first?.environment["SHOJI_RESUME"] == "claude -- '/standup '")
        box.close()
        box.openField(in: .ready("/tmp"))
        #expect(box.key("\u{f700}", plain: false) && box.suggestions.map(\.text) == ["/standup"])
    }

    @Test func nothingIsSentWithoutAFolder() {
        #expect(AskBox.folder(at: nil) == .unset && AskBox.folder(at: "") == .unset)
        #expect(AskBox.folder(at: "/nowhere/ask") == .missing("/nowhere/ask") && AskBox.folder(at: "/tmp") == .ready("/tmp"))
        box.text = "hello there"
        for folder in [AskBox.Folder.unset, .missing("/nowhere/ask"), .ready("/nowhere/ask")] {
            box.openField(in: folder)
            box.send()
            #expect(store.askId == nil && box.text == "hello there")
        }
        #expect(AskBox.cleaned(" a\r\nb\u{1b}[31m\rc\t \n") == "a\nb[31m\nc")
    }
}
