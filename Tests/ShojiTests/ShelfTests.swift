import Foundation
import Testing
@testable import Shoji

/// The shelf: card order, groups and bars, names, and adding or closing threads.
@MainActor
struct ShelfTests {
    private let first = ShojiThread(title: "first", folder: "/tmp", group: 0, order: 0)
    private let second = ShojiThread(folder: "~/code/web", group: 0, order: 1)
    private let third = ShojiThread(title: "third", group: 1, order: 0)

    private func makeStore() -> ThreadStore {
        ThreadStore(threads: [first, second])
    }

    @Test func newThreadOpensNextToTheFocusedCardInItsFolder() {
        let store = makeStore()
        store.focus(first.id)
        let id = store.newThread()
        #expect(store.shelfOrder.map(\.id) == [first.id, id, second.id])
        #expect(store.thread(id)?.folder == "/tmp")
        #expect(store.layout.visiblePanes.contains(id))
        #expect(store.focusRequest == id)

        let empty = ThreadStore(threads: [])
        let home = empty.newThread()
        #expect(empty.thread(home)?.folder == "~")
        #expect(empty.thread(home).map(empty.name) == "~")

        // The stones pick the folder.
        let picked = store.newThread(folder: "~/code/shoji")
        #expect(store.thread(picked)?.folder == "~/code/shoji")
        #expect(store.shelfOrder.map(\.id) == [first.id, picked, id, second.id])
        #expect(store.focusRequest == picked)
    }

    @Test func numbersOnlyTellApartThreadsInSameNamedFolders() {
        let store = ThreadStore(threads: [])
        let a = store.newThread()
        let b = store.newThread()
        let names = { [a, b].map { store.thread($0).map(store.name) } }
        #expect(names() == ["~", "~ 2"])

        // The newer thread carries the number, whichever got there first.
        store.send(.directory(NSHomeDirectory() + "/lab/shoji"), to: b)
        #expect(names() == ["~", "shoji"])
        store.send(.directory("/tmp/shoji"), to: a)
        #expect(names() == ["shoji", "shoji 2"])

        // A cd into a subfolder and back changes nothing in the end.
        store.send(.directory("/tmp/shoji/Sources"), to: a)
        #expect(names() == ["Sources", "shoji"])
        store.send(.directory("/tmp/shoji"), to: a)
        #expect(names() == ["shoji", "shoji 2"])
        store.move(b, by: -1)
        #expect(names() == ["shoji", "shoji 2"])

        store.rename(a, to: "api")
        #expect(names() == ["api", "shoji"])
        store.close(a)
        #expect(store.thread(b).map(store.name) == "shoji")
    }

    @Test func agentsGoByTheirTopicWhileTheyRun() {
        let store = ThreadStore(threads: [])
        let a = store.newThread()
        let b = store.newThread()
        let names = { [a, b].map { store.thread($0).map(store.name) } }

        // A title that only names the agent or repeats its command isn't a topic.
        store.send(.commandStarted("claude"), to: b)
        store.send(.title("✳ Claude Code"), to: b)
        store.send(.commandStarted("codex resume 019a"), to: a)
        store.send(.title("codex resume 019a"), to: a)
        #expect(names() == ["~", "~ 2"])

        store.send(.title("✳ Fix login flow"), to: b)
        #expect(names() == ["~", "Fix login flow"])
        store.rename(b, to: "  auth  ")
        #expect(names() == ["~", "auth"])
        store.rename(b, to: "   ")
        #expect(store.thread(b)?.title == nil)

        // Gone with the agent; the next one starts without it.
        store.send(.commandFinished(code: 0), to: b)
        #expect(names() == ["~", "~ 2"])
        store.send(.commandStarted("claude"), to: b)
        #expect(names() == ["~", "~ 2"])

        // With a session to resume, the topic is saved for when the agent isn't running: asleep, relaunched or reopened.
        store.send(.title("✳ Claude Code"), to: b)
        store.send(.working(sessionId: "s1"), to: b)
        store.send(.title("✳ Fix login flow"), to: b)
        store.send(.launched, to: b)
        #expect(names() == ["~", "Fix login flow"])
        // Resumed, the agent names itself first; the saved topic stays until a new one comes, and your rename still wins.
        store.send(.commandStarted("claude --resume s1"), to: b)
        store.send(.title("✳ Claude Code"), to: b)
        store.send(.working(sessionId: "s1"), to: b)
        #expect(names() == ["~", "Fix login flow"])
        store.send(.title("✳ Login and logout"), to: b)
        #expect(store.thread(b)?.topic == "Login and logout")
        store.rename(b, to: "auth")
        #expect(names() == ["~", "auth"])
        store.rename(b, to: "")

        // A topic the agent drops (/clear) leaves the card at once; the next session's goes with the session.
        store.send(.title("✳ Claude Code"), to: b)
        #expect(store.thread(b)?.topic == nil && names() == ["~", "~ 2"])
        store.send(.working(sessionId: "s2"), to: b)
        store.send(.title("✳ Tidy imports"), to: b)
        #expect(store.thread(b)?.topic == "Tidy imports")
        // Resumed and cleared before a topic shows: the next session doesn't inherit the old one.
        store.send(.launched, to: b)
        store.send(.commandStarted("claude --resume s2"), to: b)
        store.send(.working(sessionId: "s2"), to: b)
        #expect(names() == ["~", "Tidy imports"])
        store.send(.working(sessionId: "s3"), to: b)
        #expect(store.thread(b)?.topic == nil)
        store.send(.title("✳ Sort imports"), to: b)
        #expect(store.thread(b)?.topic == "Sort imports")
        store.send(.commandFinished(code: 0), to: b)
        #expect(store.thread(b)?.topic == nil && names() == ["~", "~ 2"])
    }

    @Test func closeAsksOnlyWhenSomethingWouldBeLost() {
        let store = makeStore()
        // Before the shell integration reports in, Shoji can't tell the shell is idle.
        store.requestClose(first.id)
        #expect(store.closeRequest == first.id)
        store.closeRequest = nil

        store.send(.directory("/tmp"), to: first.id)
        store.send(.commandStarted("pnpm dev"), to: first.id)
        store.requestClose(first.id)
        #expect(store.closeRequest == first.id)

        store.close(first.id)
        #expect(store.thread(first.id) == nil)
        #expect(store.closeRequest == nil)
        #expect(store.activities[first.id] == nil)

        store.send(.directory("/tmp"), to: second.id)
        store.requestClose(second.id)
        #expect(store.thread(second.id) == nil)
    }

    @Test func movingAcrossBarsJoinsTheNeighbouringGroup() {
        let store = ThreadStore(threads: [third, second, first])
        #expect(store.shelfOrder.map(\.id) == [first.id, second.id, third.id])
        let titles = { store.shelf.map { $0.map(store.name) } }
        #expect(titles() == [["first", "web"], ["third"]])
        #expect(!store.canMove(first.id, by: -1))
        #expect(!store.canMove(third.id, by: 1))

        store.move(second.id, by: 1)
        #expect(titles() == [["first"], ["web", "third"]])
        store.move(first.id, by: 1)
        #expect(titles() == [["first", "web", "third"]])
        store.move(third.id, by: -1)
        #expect(titles() == [["first", "third", "web"]])

        store.toggleBarBefore(third.id)
        #expect(titles() == [["first"], ["third", "web"]])
        #expect(store.hasBarBefore(third.id))
        store.toggleBarBefore(third.id)
        #expect(titles() == [["first", "third", "web"]])
    }

    @Test func marksSplitTheNumberKeysAndFollowTheCard() {
        let (threads, ids) = numberedThreads(5)
        let store = ThreadStore(threads: threads, layout: PaneLayout(.single, [ids[0]]))
        store.setMark(ids[1], to: .moon)
        store.setMark(ids[3], to: .moon)
        store.setMark(ids[4], to: .mountain)
        #expect(store.numbered(.command).map(\.id) == [ids[0], ids[2]])
        #expect(store.numbered(.optionCommand).map(\.id) == [ids[1], ids[3]])
        #expect(store.cardNumbers.isEmpty)
        store.showsCardNumbers = true
        #expect(store.cardNumbers == [ids[0]: "1", ids[2]: "2", ids[1]: "⌥1", ids[3]: "⌥2"])

        store.openThread(at: 1, keys: .optionCommand)
        #expect(store.focusRequest == ids[3])
        store.openThread(at: 1)
        #expect(store.focusRequest == ids[2])
        store.openThread(at: 2, keys: .optionCommand)
        #expect(store.focusRequest == ids[2])

        store.move(ids[3], by: -1)
        store.place(ids[1], nextTo: ids[4], after: true)
        store.toggleBarBefore(ids[3])
        #expect(store.numbered(.optionCommand).map(\.id) == [ids[3], ids[1]])
        store.setMark(ids[4], to: nil)
        #expect(store.numbered(.command).map(\.id) == [ids[0], ids[2], ids[4]])
    }

    @Test func droppingACardPlacesItBesideTheTarget() {
        let store = ThreadStore(threads: [first, second, third])
        let titles = { store.shelf.map { $0.map(store.name) } }

        store.place(first.id, nextTo: third.id, after: true)
        #expect(titles() == [["web"], ["third", "first"]])
        store.place(second.id, nextTo: first.id, after: false)
        #expect(titles() == [["third", "web", "first"]])
        store.place(first.id, nextTo: third.id, after: false)
        #expect(titles() == [["first", "third", "web"]])
        store.place(first.id, nextTo: first.id, after: true)
        #expect(titles() == [["first", "third", "web"]])
    }
}
