import Foundation
import Testing
@testable import Shoji

/// How status signals change a thread's activity: agents, commands, the shell, focus and attention.
@MainActor
struct ActivityTests {
    private let first = ShojiThread(title: "first", folder: "/tmp", group: 0, order: 0)
    private let second = ShojiThread(folder: "~/code/web", group: 0, order: 1)
    private let start = Date(timeIntervalSince1970: 1_000)

    private func makeStore() -> ThreadStore {
        ThreadStore(threads: [first, second], now: start)
    }

    @Test func claudeTurnLifecycleInsideTheShell() {
        let store = makeStore()
        #expect(store.activity(for: first.id).status == .idle)

        store.send(.commandStarted("claude"), to: first.id, at: start + 1)
        #expect(store.activity(for: first.id).agent == .claude)
        #expect(store.activity(for: first.id).status == .idle)
        #expect(store.thread(first.id)?.command == "claude")

        store.send(.working(sessionId: "s1"), to: first.id, at: start + 2)
        store.send(.working(sessionId: "s1"), to: first.id, at: start + 2.5)
        #expect(store.activity(for: first.id).status == .working)
        #expect(store.activity(for: first.id).since == start + 2)
        #expect(store.thread(first.id)?.resumeId == "s1")

        store.send(.needsYou(message: "Allow Bash"), to: first.id, at: start + 3)
        let waiting = store.activity(for: first.id)
        #expect(waiting.status == .needsYou && waiting.since == start + 3 && waiting.attention == 1 && waiting.detail == "Allow Bash")
        store.send(.userInput, to: first.id, at: start + 4)
        #expect(store.activity(for: first.id).status == .working)
        store.send(.finished, to: first.id, at: start + 5)
        #expect(store.activity(for: first.id).status == .done)

        // Quitting Claude lands back at the shell prompt with nothing left to resume.
        store.send(.commandFinished(code: 0), to: first.id, at: start + 6)
        #expect(store.activity(for: first.id).status == .idle)
        #expect(store.activity(for: first.id).agent == nil)
        #expect(store.thread(first.id)?.resumeId == nil)
        #expect(store.thread(first.id)?.command == nil)

        // Started through an alias, the hooks still mark the agent.
        store.send(.commandStarted("cc"), to: second.id)
        #expect(store.activity(for: second.id).agent == nil)
        store.send(.working(sessionId: nil), to: second.id)
        #expect(store.activity(for: second.id).agent == .claude)

        // A Codex alias's hooks name their agent, so it resumes as Codex.
        store.send(.commandStarted("cx"), to: first.id, at: start + 7)
        store.apply(StatusEvent(threadId: first.id, signal: .working(sessionId: "c2"), agent: .codex), at: start + 8)
        #expect(store.activity(for: first.id).agent == .codex)
        #expect(store.thread(first.id)?.resumeAgent == .codex)
    }

    @Test func codexTurnLifecycleInsideTheShell() {
        let store = makeStore()
        store.send(.commandStarted("codex --full-auto"), to: first.id, at: start + 1)
        #expect(store.activity(for: first.id).agent == .codex)
        #expect(store.activity(for: first.id).status == .idle)

        store.send(.working(sessionId: "c1"), to: first.id, at: start + 2)
        #expect(store.activity(for: first.id).status == .working)
        #expect(store.thread(first.id)?.resumeId == "c1")
        #expect(store.thread(first.id)?.resumeAgent == .codex)
        #expect(store.activity(for: first.id).agent == .codex)
        store.send(.needsYou(message: "Allow Bash: ls"), to: first.id, at: start + 3)
        #expect(store.activity(for: first.id).detail == "Allow Bash: ls")
        store.send(.finished, to: first.id, at: start + 4)
        #expect(store.activity(for: first.id).status == .done)

        // A dead shell forgets the command but keeps the session and its CLI for Restart.
        store.send(.exited(code: 1), to: first.id, at: start + 5)
        #expect(store.thread(first.id)?.command == nil)
        #expect(store.thread(first.id)?.resumeId == "c1" && store.thread(first.id)?.resumeAgent == .codex)
    }

    @Test func agentsUnusedForTheSetDaysGoToSleep() {
        let store = makeStore()
        // Steps of half the wait.
        let half = store.sleepAfter / 2
        #expect(store.sleepAfter == 3 * 86400)
        store.send(.launched, to: first.id, at: start)
        store.send(.commandStarted("claude"), to: first.id, at: start + 1)
        store.send(.working(sessionId: "s1"), to: first.id, at: start + 2)
        store.send(.title("Fix login flow"), to: first.id, at: start + 3)
        store.send(.finished, to: first.id, at: start + 60)
        // Keys typed into a pane not at the keyboard are the terminal's own replies; they don't count.
        store.send(.userInput, to: first.id, at: start + half)
        #expect(store.putForgottenAgentsToSleep(at: start + 2 * half - 60) == [])

        // Opening it counts as use.
        store.focus(first.id, at: start + half)
        #expect(store.putForgottenAgentsToSleep(at: start + 2 * half + 600) == [])
        #expect(store.putForgottenAgentsToSleep(at: start + 3 * half) == [first.id])
        #expect(store.thread(first.id)?.isAsleep == true)
        #expect(store.thread(first.id)?.resumeId == "s1")
        #expect(store.putForgottenAgentsToSleep(at: start + 4 * half) == [])
        // A thread without a session (`second`) never sleeps.
        #expect(store.thread(second.id)?.isAsleep == nil)

        // Other commands first, an agent's included, keep it asleep with its session and topic; Return on the resume wakes it.
        store.send(.launched, to: first.id, at: start + 3 * half)
        for line in ["git pull", "claude --version"] {
            store.send(.commandStarted(line), to: first.id, at: start + 5 * half)
            store.send(.title("Another agent's topic"), to: first.id, at: start + 5 * half)
            store.send(.commandFinished(code: 0), to: first.id, at: start + 5 * half)
        }
        #expect(store.thread(first.id)?.isAsleep == true && store.thread(first.id)?.resumeId == "s1")
        #expect(store.thread(first.id)?.topic == "Fix login flow")
        store.send(.commandStarted("claude --resume s1"), to: first.id, at: start + 5 * half)
        #expect(store.thread(first.id)?.isAsleep == nil)

        // Working counts as use, but a turn interrupted with Esc (no hook, still Working) sleeps a full wait later.
        store.send(.working(sessionId: "s1"), to: first.id, at: start + 5 * half)
        #expect(store.putForgottenAgentsToSleep(at: start + 6 * half) == [])
        #expect(store.putForgottenAgentsToSleep(at: start + 7 * half) == [first.id])

        // More days wait longer, and 0 keeps them up.
        store.send(.commandStarted("claude --resume s1"), to: first.id, at: start + 8 * half)
        store.send(.working(sessionId: "s1"), to: first.id, at: start + 8 * half)
        store.sleepAfterDays = 6
        #expect(store.putForgottenAgentsToSleep(at: start + 11 * half) == [])
        store.sleepAfterDays = 0
        #expect(store.putForgottenAgentsToSleep(at: start + 99 * half) == [])
        store.sleepAfterDays = 6
        #expect(store.putForgottenAgentsToSleep(at: start + 12 * half) == [first.id])

        // Another agent started there instead takes the thread over, without the sleeper's topic.
        store.send(.launched, to: first.id, at: start + 12 * half)
        store.send(.commandStarted("codex"), to: first.id, at: start + 12 * half)
        store.send(.working(sessionId: "c9"), to: first.id, at: start + 12 * half)
        #expect(store.thread(first.id)?.resumeId == "c9" && store.thread(first.id)?.topic == nil)
    }

    @Test func commandsRunAndFinish() {
        let store = makeStore()
        store.send(.commandStarted("pnpm dev"), to: first.id, at: start + 1)
        #expect(store.activity(for: first.id).status == .running)

        store.send(.commandFinished(code: 130), to: first.id, at: start + 2)
        #expect(store.activity(for: first.id).status == .idle)

        store.send(.commandStarted("pnpm build"), to: first.id, at: start + 3)
        store.send(.commandFinished(code: 1), to: first.id, at: start + 4)
        #expect(store.activity(for: first.id).status == .exited(code: 1))
        #expect(store.activity(for: first.id).isAlive)

        store.focus(first.id)
        #expect(store.activity(for: first.id).status == .idle)

        store.send(.finished, to: UUID())
        #expect(store.activities.count == 2)
    }

    @Test func quittingWouldStopOnlyBusyThreads() {
        let store = makeStore()
        #expect(store.busyThreads.isEmpty)
        // An agent at its own prompt resumes on relaunch, so it isn't busy.
        store.send(.commandStarted("pnpm dev"), to: first.id)
        store.send(.commandStarted("claude"), to: second.id)
        #expect(store.busyThreads.map(\.id) == [first.id])
        store.send(.working(sessionId: nil), to: second.id)
        #expect(store.busyThreads.map(\.id) == [first.id, second.id])
        store.send(.needsYou(message: nil), to: second.id)
        #expect(store.busyThreads.map(\.id) == [first.id, second.id])
        store.send(.finished, to: second.id)
        store.send(.commandFinished(code: 130), to: first.id)
        #expect(store.busyThreads.isEmpty)
    }

    @Test func directoryReportsUpdateTheFolder() {
        let store = makeStore()
        store.send(.directory(NSHomeDirectory() + "/lab/shoji"), to: second.id)
        #expect(store.thread(second.id)?.folder == "~/lab/shoji")
        #expect(store.thread(second.id).map(store.name) == "shoji")
        #expect(store.activity(for: second.id).isIntegrated)
    }

    @Test func shellExitEndsTheThreadUntilRestart() {
        let store = makeStore()
        store.send(.commandStarted("claude"), to: first.id)
        store.send(.needsYou(message: "Allow Bash"), to: first.id)
        store.send(.exited(code: 0), to: first.id)
        #expect(!store.activity(for: first.id).isAlive)
        #expect(store.activity(for: first.id).agent == nil)
        // Its question died with it, so the card's count goes too.
        #expect(store.activity(for: first.id).attention == 0 && store.activity(for: first.id).detail == nil)
        store.focus(first.id)
        #expect(store.activity(for: first.id).status == .exited(code: 0))

        store.send(.launched, to: first.id, at: start + 9)
        #expect(store.activity(for: first.id) == ThreadActivity(launchedAt: start + 9))

        // A relaunch hands the saved command to the prompt but keeps the session.
        let saved = ShojiThread(resumeId: "s1", command: "claude")
        let relaunched = ThreadStore(threads: [saved])
        relaunched.send(.launched, to: saved.id)
        #expect(relaunched.thread(saved.id)?.command == nil)
        #expect(relaunched.thread(saved.id)?.resumeId == "s1")
    }

    @Test func focusClearsAttentionAndMarksDoneAsSeen() {
        let store = makeStore()
        store.send(.needsYou(message: nil), to: first.id)
        store.send(.finished, to: first.id)
        #expect(store.activity(for: first.id).attention == 1)

        store.focus(first.id)
        #expect(store.focusedThreadId == first.id)
        #expect(store.activity(for: first.id).attention == 0)
        #expect(store.activity(for: first.id).status == .idle)

        // With Shoji in the background even the focused pane is out of sight.
        store.isAppActive = false
        store.send(.working(sessionId: nil), to: first.id)
        store.send(.finished, to: first.id)
        #expect(store.wantsYou(first.id))
        store.isAppActive = true
        #expect(!store.wantsYou(first.id))
        #expect(store.activity(for: first.id).status == .idle)
    }

    @Test func bellOnlyEscalatesWorkingAgents() {
        let store = makeStore()
        store.send(.commandStarted("make"), to: second.id)
        store.send(.bell, to: second.id)
        #expect(store.activity(for: second.id).status == .running)

        store.send(.working(sessionId: nil), to: first.id)
        store.send(.bell, to: first.id)
        #expect(store.activity(for: first.id).status == .needsYou)
    }

    @Test func aTurnFinishedOutOfSightWantsYouUntilSeen() {
        let store = makeStore()
        store.focus(second.id)
        store.send(.working(sessionId: nil), to: first.id)
        store.send(.finished, to: first.id)
        #expect(store.activity(for: first.id).status == .done)
        #expect(store.wantsYou(first.id))

        // Waiting on an answer comes first wherever its card is: Hachi's count, the Dock badge, notifications.
        store.send(.needsYou(message: nil), to: second.id)
        #expect(store.wantingYou.map(\.id) == [second.id, first.id])
        store.send(.working(sessionId: nil), to: second.id)

        #expect(store.openNextNeedingYou())
        #expect(store.focusRequest == first.id)

        store.hachiOnFinish = false
        #expect(!store.wantsYou(first.id))
        #expect(!store.openNextNeedingYou())
        store.hachiOnFinish = true

        store.focus(first.id)
        #expect(!store.wantsYou(first.id))
        #expect(store.activity(for: first.id).status == .idle)

        // Watching it finish is the quiet tick.
        store.send(.working(sessionId: nil), to: first.id)
        store.send(.finished, to: first.id)
        #expect(store.activity(for: first.id).status == .done && !store.wantsYou(first.id))

        // A new turn clears the mark before anyone looks.
        store.focus(second.id)
        store.send(.working(sessionId: nil), to: first.id)
        store.send(.finished, to: first.id)
        #expect(store.wantsYou(first.id))
        store.send(.working(sessionId: nil), to: first.id)
        #expect(!store.wantsYou(first.id))
    }
}
