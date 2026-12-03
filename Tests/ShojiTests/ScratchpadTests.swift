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
}
