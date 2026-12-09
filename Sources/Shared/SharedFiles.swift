import AppKit

/// Files both apps use. Debug builds get `Shoji-Debug`, so a dev build never touches the installed apps' files.
enum SharedFiles {
    static let folder: URL = {
        #if DEBUG
        let name = "Shoji-Debug"
        #else
        let name = "Shoji"
        #endif
        let folder = URL.applicationSupportDirectory.appending(path: name, directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }()

    /// Shoji's scratchpad and the dog's Memo.
    static var memo: URL { folder.appending(path: "memo.md") }

    static var keys: URL { folder.appending(path: "keys.txt") }

    /// Where the note lived before; read once, never written or removed.
    static var legacyNotes: [URL] {
        var notes = [folder.appending(path: "scratchpad.txt")]
        #if !DEBUG
        notes.append(URL.homeDirectory.appending(path: ".config/dogbar/memo.md"))
        #endif
        return notes
    }

    /// Joins the old notes into `memo` once. Both apps may race here at login, writing the same text.
    static func prepareMemo(at memo: URL = memo, from legacy: [URL] = legacyNotes) {
        guard !FileManager.default.fileExists(atPath: memo.path(percentEncoded: false)) else { return }
        var texts: [String] = []
        for url in legacy {
            guard let raw = try? String(contentsOf: url, encoding: .utf8) else { continue }
            let text = raw.trimmingCharacters(in: .newlines)
            guard !text.trimmingCharacters(in: .whitespaces).isEmpty, !texts.contains(text) else { continue }
            texts.append(text)
        }
        try? FileManager.default.createDirectory(at: memo.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? (texts.isEmpty ? "" : texts.joined(separator: "\n\n") + "\n").write(to: memo, atomically: true, encoding: .utf8)
    }

    static func openInTextEdit(_ url: URL) {
        guard let textEdit = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.TextEdit") else { return }
        NSWorkspace.shared.open([url], withApplicationAt: textEdit, configuration: NSWorkspace.OpenConfiguration())
    }
}
