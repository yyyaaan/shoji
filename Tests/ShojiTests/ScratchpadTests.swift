import Foundation
import Testing
@testable import Shoji

@MainActor
struct ScratchpadTests {
    @Test func keepsItsTextAndClosesOnlyFromItsWindow() async throws {
        let file = FileManager.default.temporaryDirectory.appending(path: "scratchpad-\(UUID()).txt")
        defer { try? FileManager.default.removeItem(at: file) }
        let scratchpad = Scratchpad(fileURL: file, saveDelay: .milliseconds(20))
        #expect(scratchpad.text.isEmpty)

        // ⇧⌘K opens it; away from its window it asks for the keyboard back, and closes only from there.
        scratchpad.toggle()
        #expect(scratchpad.isOpen)
        scratchpad.toggle()
        #expect(scratchpad.isOpen && scratchpad.focusRequest == 1)
        scratchpad.isKey = true
        scratchpad.toggle()
        #expect(!scratchpad.isOpen && !scratchpad.isKey)

        // Saved a moment after typing stops, and read back next launch.
        scratchpad.text = "git log --oneline -5"
        #expect(Scratchpad(fileURL: file).text.isEmpty)
        try await Task.sleep(for: .milliseconds(200))
        #expect(Scratchpad(fileURL: file).text == "git log --oneline -5")

        // Closing saves at once.
        scratchpad.isOpen = true
        scratchpad.text = "npm run dev -- --port 4000"
        scratchpad.close()
        #expect(Scratchpad(fileURL: file).text == "npm run dev -- --port 4000")
    }

    @Test func sharesItsFileWithTheDog() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "memo-\(UUID())", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let memo = folder.appending(path: "memo.md"), scratch = folder.appending(path: "scratchpad.txt"), dog = folder.appending(path: "dog.md")

        // The first launch joins both old notes, the same text once, and never redoes it.
        try "ssh box\n".write(to: scratch, atomically: true, encoding: .utf8)
        try "**standup** 9.30\n".write(to: dog, atomically: true, encoding: .utf8)
        SharedFiles.prepareMemo(at: memo, from: [scratch, dog, scratch])
        #expect(try String(contentsOf: memo, encoding: .utf8) == "ssh box\n\n**standup** 9.30\n")
        try "kept".write(to: memo, atomically: true, encoding: .utf8)
        SharedFiles.prepareMemo(at: memo, from: [scratch])
        #expect(try String(contentsOf: memo, encoding: .utf8) == "kept")

        // The dog's edits come in while nothing typed here is waiting to be saved, and on opening.
        let scratchpad = Scratchpad(fileURL: memo, saveDelay: .seconds(60))
        try "from the dog".write(to: memo, atomically: true, encoding: .utf8)
        scratchpad.toggle()
        #expect(scratchpad.text == "from the dog")

        // Typing not yet saved wins over the file, and is what gets written.
        scratchpad.text = "typed here"
        try "from the dog again".write(to: memo, atomically: true, encoding: .utf8)
        scratchpad.reloadIfChanged()
        #expect(scratchpad.text == "typed here")
        scratchpad.saveNow()
        #expect(try String(contentsOf: memo, encoding: .utf8) == "typed here")
    }

    @Test func watchesForTheDogsSaves() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "memo-\(UUID())", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let memo = folder.appending(path: "memo.md")
        try "before".write(to: memo, atomically: true, encoding: .utf8)
        let scratchpad = Scratchpad(fileURL: memo, saveDelay: .seconds(60))
        scratchpad.watch()

        // An atomic save, as the dog makes, replaces the file; the folder's watch still sees it.
        try "after".write(to: memo, atomically: true, encoding: .utf8)
        for _ in 0..<20 where scratchpad.text != "after" { try await Task.sleep(for: .milliseconds(50)) }
        #expect(scratchpad.text == "after")
    }
}
