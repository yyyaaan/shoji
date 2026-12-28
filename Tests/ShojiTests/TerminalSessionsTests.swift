import AppKit
import Testing
@testable import Shoji

@MainActor
struct TerminalSessionsTests {
    final class FakeBackend: TerminalBackend {
        let view = NSView()
        var onEvent: ((TerminalEvent) -> Void)?
        var onOpenLink: ((String) -> Bool)?
        var launches: [TerminalLaunch] = []
        var terminated = false
        var fontSize: CGFloat = 0
        var focused = 0
        var hasChildProcesses = false

        func start(_ launch: TerminalLaunch) { launches.append(launch) }
        func terminate() { terminated = true }
        func focus() { focused += 1 }
        func setFontSize(_ size: CGFloat) { fontSize = size }
        func setBackgroundOpacity(_ opacity: Double) {}
        func paste(_ text: String) {}
        func screenLines() -> [String] { [] }
    }

    private let task = ShojiThread(title: "t", folder: "/tmp")
    private let context = LaunchContext(shell: "/bin/zsh", socketPath: "/tmp/s.sock", hookScript: nil, zsh: nil, environment: [:])

    @MainActor
    final class Terminals {
        private(set) var made: [FakeBackend] = []

        func make() -> FakeBackend {
            made.append(FakeBackend())
            return made[made.count - 1]
        }
    }

    private func makeSessions(_ store: ThreadStore) -> (TerminalSessions, Terminals) {
        let terminals = Terminals()
        return (TerminalSessions(store: store, context: context) { terminals.make() }, terminals)
    }

    @Test func syncFollowsTheThreadList() throws {
        let store = ThreadStore(threads: [task])
        let (sessions, terminals) = makeSessions(store)
        sessions.sync()
        #expect(terminals.made.count == 1)
        #expect(terminals.made[0].launches.count == 1)

        store.close(task.id)
        sessions.sync()
        #expect(terminals.made[0].terminated)
        #expect(sessions.terminal(for: task.id) == nil)
    }

    @Test func restartIgnoresTheOldProcessAndKeepsTheKeyboard() throws {
        let store = ThreadStore(threads: [task], layout: PaneLayout(.single, [task.id]))
        let (sessions, terminals) = makeSessions(store)
        sessions.sync()
        let old = terminals.made[0]
        sessions.restart(task.id)
        #expect(old.terminated)
        #expect(terminals.made.count == 2)
        #expect(store.focusRequest == nil)

        old.onEvent?(.exited(code: nil))
        #expect(store.activity(for: task.id).isAlive)
        terminals.made[1].onEvent?(.exited(code: 1))
        #expect(store.activity(for: task.id).status == .exited(code: 1))

        // Its view goes with it, so restarting your own pane asks for the keyboard back.
        store.focus(task.id)
        sessions.restart(task.id)
        #expect(store.focusRequest == task.id)
    }

    @Test func aForgottenAgentIsRelaunchedWithItsResumeAtThePrompt() throws {
        let agent = ShojiThread(folder: "/tmp", resumeId: "s1", resumeAgent: .claude, lastActive: .now - 9 * 86400)
        let store = ThreadStore(threads: [agent])
        var zsh = context
        zsh.zsh = LaunchContext.Zsh(dotDir: "/support/zsh", script: "/shoji.zsh")
        let terminals = Terminals()
        let sessions = TerminalSessions(store: store, context: zsh) { terminals.make() }
        sessions.sync()
        #expect(terminals.made[0].launches[0].environment["SHOJI_RESUME"] == "claude --resume s1")

        store.send(.commandStarted("claude --resume s1"), to: agent.id)
        sessions.putForgottenAgentsToSleep()
        #expect(terminals.made[0].terminated)
        let relaunch = try #require(terminals.made.last?.launches.first)
        #expect(terminals.made.count == 2)
        #expect(relaunch.environment["SHOJI_PREFILL"] == "claude --resume s1")
        #expect(relaunch.environment["SHOJI_RESUME"] == nil)
    }

    @Test func eachTerminalFollowsTheTextSizePlusItsThreadsSteps() {
        let small = ShojiThread(folder: "/tmp", textSteps: -1)
        let store = ThreadStore(threads: [task, small])
        let (sessions, terminals) = makeSessions(store)
        sessions.sync()
        #expect(terminals.made.map(\.fontSize) == [13, 11])

        sessions.textZoom = 1.1
        #expect(terminals.made.map(\.fontSize) == [14.5, 13])
        store.stepTextSize(of: small.id, by: nil, global: 1.1)
        sessions.applyTextSizes()
        #expect(terminals.made.map(\.fontSize) == [14.5, 14.5])
    }

    @Test func quickTerminalEndsIdleOrJoinsTheShelfStillRunning() throws {
        let store = ThreadStore(threads: [task], layout: PaneLayout(.single, [task.id]))
        let (sessions, terminals) = makeSessions(store)
        sessions.sync()
        store.focus(task.id)

        // It opens in your thread's folder. Its window stays open beside the panes: ⌘K brings it back
        // to the keyboard, and closes it only from there. An idle shell just ends.
        sessions.togglePopup()
        let idle = try #require(terminals.made.last)
        #expect(idle.launches.first?.directory == "/tmp")
        idle.onEvent?(.focused)
        #expect(store.focusedThreadId == task.id)
        sessions.togglePopup()
        #expect(idle.focused == 1 && sessions.popup != nil)
        sessions.popupKeyChanged(true)
        sessions.togglePopup()
        #expect(idle.terminated && sessions.popup == nil && store.threads.count == 1)
        #expect(store.focusRequest == task.id)

        // A shell ending on its own while another window has the keyboard leaves the keyboard there.
        store.focus(task.id)
        sessions.togglePopup()
        terminals.made.last?.onEvent?(.exited(code: 0))
        #expect(sessions.popup == nil && store.focusRequest == nil)

        // Esc closes it only while nothing runs under its shell.
        sessions.togglePopup()
        let escaped = try #require(terminals.made.last)
        escaped.hasChildProcesses = true
        #expect(!sessions.popupKey("\u{1b}", plain: true) && sessions.popup != nil)
        escaped.hasChildProcesses = false
        escaped.onEvent?(.commandStarted("vim"))
        #expect(!sessions.popupKey("\u{1b}", plain: true) && sessions.popup != nil)
        escaped.onEvent?(.commandFinished(0))
        #expect(!sessions.popupKey("q", plain: true) && sessions.popup != nil)
        #expect(sessions.popupKey("\u{1b}", plain: true) && sessions.popup == nil && escaped.terminated)

        // Still running something: the same shell becomes a card after yours, without a pane.
        sessions.togglePopup()
        let busy = try #require(terminals.made.last)
        busy.onEvent?(.directory("/tmp/site"))
        busy.onEvent?(.commandStarted("python3 -m http.server"))
        sessions.closePopup()
        let adopted = try #require(store.threads.last)
        #expect(!busy.terminated)
        #expect(sessions.terminal(for: adopted.id) === busy)
        #expect(store.shelfOrder.map(\.id) == [task.id, adopted.id])
        #expect(adopted.folder == "/tmp/site" && adopted.command == "python3 -m http.server")
        #expect(store.activity(for: adopted.id).status == .running)
        #expect(store.layout.panes == [task.id])
        busy.onEvent?(.commandFinished(0))
        #expect(store.activity(for: adopted.id).status == .idle)

        // `exit` closes it too.
        sessions.togglePopup()
        terminals.made.last?.onEvent?(.exited(code: 0))
        #expect(sessions.popup == nil)

        // mdv reads a file in its place. A short file prints and mdv exits: the window stays until q or Esc.
        sessions.openReader("/tmp/notes.md")
        let short = try #require(terminals.made.last)
        #expect(short.launches.first?.arguments == ["-l", "-i", "-c", "exec mdv -images always -- /tmp/notes.md"])
        #expect(short.launches.first?.directory == "/tmp" && short.launches.first?.environment["SHOJI_ZSH"] == nil)
        short.onEvent?(.exited(code: 0))
        #expect(sessions.popup?.reader?.finished == true)
        #expect(!sessions.popupKey("j", plain: true) && sessions.popup != nil)
        #expect(sessions.popupKey("q", plain: true) && sessions.popup == nil)

        // A long one waits in the pager: its q reaches mdv, and the window goes when mdv does.
        sessions.openReader("/tmp/notes.md")
        let long = try #require(terminals.made.last)
        long.hasChildProcesses = true
        #expect(!sessions.popupKey("\u{f701}", plain: false) && !sessions.popupKey("Q", plain: false))
        long.onEvent?(.exited(code: 0))
        #expect(sessions.popup == nil)
    }

    @Test func clickedMarkdownPathsResolveFromTheThreadsFolder() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "md-\(UUID())")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try "# Plan".write(to: folder.appending(path: "PLAN.md"), atomically: true, encoding: .utf8)
        try "x".write(to: folder.appending(path: "main.swift"), atomically: true, encoding: .utf8)
        let dir = folder.path(percentEncoded: false)
        let plan = (folder.appending(path: "PLAN.md").path(percentEncoded: false) as NSString).standardizingPath

        #expect(TerminalSessions.markdownPath(for: "PLAN.md", in: dir) == plan)
        #expect(TerminalSessions.markdownPath(for: "./PLAN.md:12", in: dir) == plan)
        #expect(TerminalSessions.markdownPath(for: "PLAN.md:12:4", in: dir) == plan)
        #expect(TerminalSessions.markdownPath(for: "file://" + plan, in: "/") == plan)
        #expect(TerminalSessions.markdownPath(for: "main.swift", in: dir) == nil)
        #expect(TerminalSessions.markdownPath(for: "README.md", in: dir) == nil)
        #expect(TerminalSessions.markdownPath(for: "https://example.com/a.md", in: dir) == nil)

        // Every choice gets the resolved path; mdv falls back to the default app when it isn't found.
        let (sessions, _) = makeSessions(ThreadStore(threads: []))
        var opened: [String] = []
        sessions.openFile = { opened.append("\($1)|\($0.path(percentEncoded: false))") }
        #expect(sessions.openMarkdown("./PLAN.md:12", in: dir, with: "com.example.app"))
        #expect(sessions.openMarkdown("PLAN.md", in: dir, with: ""))
        #expect(sessions.openMarkdown("PLAN.md", in: dir, with: ShojiOptions.mdv))
        #expect(opened == ["com.example.app|\(plan)", "|\(plan)", "|\(plan)"])
        #expect(!sessions.openMarkdown("main.swift", in: dir, with: ""))
        sessions.markdownReaderFound = true
        #expect(sessions.openMarkdown("PLAN.md", in: dir, with: ShojiOptions.mdv))
        #expect(opened.count == 3 && sessions.popup?.reader?.file == "PLAN.md")
    }

    @Test func theOldMdvSwitchCarriesOver() throws {
        let suite = "md-\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        #expect(ShojiOptions.markdownApp(in: defaults) == "")
        defaults.set(true, forKey: "readsMarkdownWithMdv")
        #expect(ShojiOptions.markdownApp(in: defaults) == ShojiOptions.mdv)
        defaults.set("", forKey: ShojiOptions.markdownApp)
        #expect(ShojiOptions.markdownApp(in: defaults) == "")
    }

    @Test func theOldSleepSwitchCarriesOver() throws {
        let suite = "sleep-\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        #expect(ShojiOptions.sleepAfterDays(in: defaults) == 3)
        defaults.set(false, forKey: "sleepsIdleAgents")
        #expect(ShojiOptions.sleepAfterDays(in: defaults) == 0)
        for (set, days) in [(1, 1), (14, 14), (-2, 0), (9999, 365)] {
            defaults.set(set, forKey: ShojiOptions.sleepAfterDays)
            #expect(ShojiOptions.sleepAfterDays(in: defaults) == days)
        }
    }

    @Test func agentsInAContainerReportThroughTheirTerminal() throws {
        let store = ThreadStore(threads: [task])
        let (sessions, terminals) = makeSessions(store)
        sessions.sync()
        let terminal = try #require(terminals.made.first)
        func hook(_ agent: String, _ json: String) throws -> TerminalEvent {
            try #require(TerminalEvent(shojiReport: "ShojiEvent=hook;\(agent);" + Data(json.utf8).base64EncodedString()))
        }

        terminal.onEvent?(.commandStarted("docker exec -it app bash"))
        terminal.onEvent?(try hook("codex", #"{"hook_event_name":"UserPromptSubmit","session_id":"s1"}"#))
        var activity = store.activity(for: task.id)
        #expect(activity.status == .working && activity.agent == .codex)
        // The session is in the container; a relaunch must not resume it on the Mac.
        #expect(store.thread(task.id)?.resumeId == nil)
        terminal.onEvent?(try hook("codex", #"{"hook_event_name":"PermissionRequest","tool_name":"Bash","tool_input":{"command":"rm -rf dist"}}"#))
        activity = store.activity(for: task.id)
        #expect(activity.status == .needsYou && activity.detail == "Allow Bash: rm -rf dist")
        terminal.onEvent?(try hook("codex", #"{"hook_event_name":"Stop"}"#))
        #expect(store.activity(for: task.id).status == .done)

        #expect(TerminalEvent(shojiReport: "ShojiEvent=hook;opencode;e30=") == nil)
        #expect(TerminalEvent(shojiReport: "ShojiEvent=hook;claude;not base64!") == nil)
        let settings = try JSONSerialization.jsonObject(with: Data(ContainerHooks.claudeSettings.utf8)) as? [String: [String: Any]]
        #expect(settings?["hooks"]?.keys.sorted() == ClaudeHooks.events.sorted())
        #expect(ContainerHooks.claudeSettings.contains("ShojiEvent=hook;claude;") && ContainerHooks.codexConfig.contains("ShojiEvent=hook;codex;"))
    }
}
