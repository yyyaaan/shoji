import Foundation
import Testing
@testable import Shoji

@MainActor
struct AskHachiTests {
    private let mine = ShojiThread(title: "mine", folder: "/tmp")
    private let store: ThreadStore

    init() {
        store = ThreadStore(threads: [mine], layout: PaneLayout(.single, [mine.id]))
        store.focus(mine.id)
    }

    private func hachi(timeout: Duration = .seconds(10)) -> AskHachi {
        AskHachi(refocus: { [store] in store.refocus() }, environment: ProcessInfo.processInfo.environment, defaults: nil, timeout: timeout)
    }

    private func ask(_ hachi: AskHachi, _ text: String, command: String) {
        hachi.open(command: command)
        hachi.keyChanged(true)
        hachi.text = text
        #expect(hachi.key("\r", plain: true))
    }

    private func waitUntil(_ condition: () -> Bool) async throws {
        for _ in 0..<500 where !condition() { try await Task.sleep(for: .milliseconds(20)) }
        #expect(condition())
    }

    @Test func theQuestionIsOneArgumentAfterTheCommandsOwn() async throws {
        let hachi = hachi()
        let question = "it's \"two\"\n-- $HOME `x` *?"
        ask(hachi, question, command: "printf '%s|' first")
        #expect(hachi.stage == .working && hachi.text == question)
        try await waitUntil { hachi.stage != .working }
        #expect(hachi.stage == .done("first|\(question)|"))
        // More than one line is for reading: it stays, and closing starts afresh.
        #expect(hachi.isOpen && hachi.key("\u{1b}", plain: true))
        #expect(!hachi.isOpen && hachi.text.isEmpty && store.focusRequest == mine.id)
    }

    @Test func aShortReplyClosesByItself() async throws {
        let hachi = hachi()
        ask(hachi, "open the readme", command: "echo Opened; :")
        try await waitUntil { hachi.stage == .done("Opened") }
        #expect(hachi.isOpen)
        try await waitUntil { !hachi.isOpen }
        #expect(hachi.text.isEmpty)
    }

    @Test func anythingButDoneKeepsTheQuestionToChange() async throws {
        let hachi = hachi()
        ask(hachi, "open the raedme", command: "echo noise >&2; echo 'No match'; exit 3;")
        try await waitUntil { hachi.stage == .notDone("No match", code: 3) }
        #expect(hachi.isOpen && hachi.text == "open the raedme")
        hachi.text = "open the readme"
        #expect(hachi.stage == .typing)

        // Nothing on stdout: what went wrong is on stderr.
        ask(hachi, "open it", command: "/nowhere/hachi")
        try await waitUntil { hachi.stage != .working }
        guard case .notDone(let reply, code: 127) = hachi.stage else { return #expect(Bool(false), "\(hachi.stage)") }
        #expect(reply.contains("/nowhere/hachi"))
    }

    @Test func escClosingAndTheTimeoutStopIt() async throws {
        let pidFile = FileManager.default.temporaryDirectory.appending(path: "hachi-pid-\(UUID())")
        defer { try? FileManager.default.removeItem(at: pidFile) }
        // The sleep is a child of the shell, as `claude` is of a script.
        let command = "sleep 60 & echo $! > '\(pidFile.path)'; wait; true"
        func childPID() async throws -> pid_t {
            var pid: pid_t?
            try await waitUntil {
                pid = (try? String(contentsOf: pidFile, encoding: .utf8)).flatMap { pid_t($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
                return pid != nil
            }
            try? FileManager.default.removeItem(at: pidFile)
            return try #require(pid)
        }

        let hachi = hachi()
        ask(hachi, "slow", command: command)
        var child = try await childPID()
        // A click elsewhere in Shoji leaves it running; Esc stops it, then closes.
        hachi.keyChanged(false)
        #expect(hachi.isOpen && hachi.stage == .working)
        #expect(hachi.key("\u{1b}", plain: true) && hachi.stage == .typing && hachi.isOpen && hachi.text == "slow")
        try await waitUntil { kill(child, 0) != 0 }

        ask(hachi, "slow", command: command)
        child = try await childPID()
        hachi.keyChanged(true)
        hachi.toggle()
        #expect(!hachi.isOpen && hachi.text == "slow")
        try await waitUntil { kill(child, 0) != 0 }

        // One that ignores a polite stop is killed after five seconds.
        ask(hachi, "stubborn", command: "trap '' TERM; \(command)")
        child = try await childPID()
        hachi.close()
        try await waitUntil { kill(child, 0) != 0 }

        let hasty = self.hachi(timeout: .seconds(5))
        ask(hasty, "slow", command: command)
        child = try await childPID()
        try await waitUntil { hasty.stage != .working }
        guard case .notDone(_, code: nil) = hasty.stage else { return #expect(Bool(false), "\(hasty.stage)") }
        try await waitUntil { kill(child, 0) != 0 }
    }

    @Test func recentQuestionsAndNoCommand() async throws {
        let hachi = hachi()
        ask(hachi, "one", command: "true")
        try await waitUntil { hachi.stage == .done("Done") }
        hachi.close()
        hachi.open(command: "exit 3;")
        #expect(hachi.suggestions.isEmpty)
        #expect(hachi.key("\u{f700}", plain: false) && hachi.suggestions == ["one"])
        #expect(hachi.key("\r", plain: true) && hachi.text == "one" && hachi.stage == .working)
        hachi.close()

        hachi.open(command: "")
        hachi.send()
        #expect(hachi.stage == .typing && hachi.text == "one")
        #expect(AskHachi.cleaned(" a\r\nb\u{1b}[31m\rc\t \n") == "a\nb[31m\nc")
    }
}
