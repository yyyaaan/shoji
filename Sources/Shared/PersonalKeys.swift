import Foundation

struct KeyGroup: Equatable {
    struct Key: Equatable {
        let caps: String
        let label: String
    }

    let title: String
    let keys: [Key]
}

/// The user's shortcut lists for any app (`keys.txt`), shown by the dog's Keys module and Shoji's ⌘/ sheet.
enum PersonalKeys {
    static let starter = """
    # Mac
    fn⌃F3    Dock

    # Zed
    ⇧⌘E    Files · reveal
    ⇧⌘G    Git
    ⇧⌘A    Agent
    ⌘1    Editor
    ⌘B    Left dock
    ⌘R    Right dock
    ⇧Esc    Zoom panel
    ⌃Tab    Tabs · threads
    ⌃⇧R    Agent diff
    ⌘>    To agent
    ⌘P    Files
    ⇧⌘P    Commands
    ⌃-    Back
    ⌃_    Forward

    """

    /// Both apps show the lists at full height, so a long file shows only this many keys.
    static let limit = 24

    static func load(from url: URL = SharedFiles.keys) -> (groups: [KeyGroup], hidden: Int) {
        capped(parse((try? String(contentsOf: url, encoding: .utf8)) ?? starter))
    }

    static func capped(_ groups: [KeyGroup], to limit: Int = limit) -> (groups: [KeyGroup], hidden: Int) {
        var left = limit, kept: [KeyGroup] = []
        for group in groups where left > 0 {
            kept.append(KeyGroup(title: group.title, keys: Array(group.keys.prefix(left))))
            left -= kept.last!.keys.count
        }
        return (kept, groups.reduce(0) { $0 + $1.keys.count } - kept.reduce(0) { $0 + $1.keys.count })
    }

    /// Split at the first tab or double space, since caps like `C 1–9` hold single ones.
    static func parse(_ text: String) -> [KeyGroup] {
        var groups: [KeyGroup] = []
        var title: String?
        var keys: [KeyGroup.Key] = []
        func flush() {
            if let title, !keys.isEmpty { groups.append(KeyGroup(title: title, keys: keys)) }
            keys = []
        }
        for line in text.split(separator: "\n", omittingEmptySubsequences: true) {
            let line = line.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("#") {
                flush()
                title = line.drop(while: { $0 == "#" }).trimmingCharacters(in: .whitespaces)
            } else if let gap = line.firstRange(of: #/\t|\s{2,}/#) {
                let caps = line[..<gap.lowerBound].trimmingCharacters(in: .whitespaces)
                let label = line[gap.upperBound...].trimmingCharacters(in: .whitespaces)
                if !caps.isEmpty && !label.isEmpty { keys.append(.init(caps: caps, label: label)) }
            }
        }
        flush()
        return groups
    }

    /// Starts the file from the starter list.
    static func edit(at url: URL = SharedFiles.keys) {
        if !FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) {
            try? starter.write(to: url, atomically: true, encoding: .utf8)
        }
        SharedFiles.openInTextEdit(url)
    }
}

enum DogbarKeys {
    static let panel = KeyGroup(title: "Dogbar", keys: [
        ("⌃⌥D", "Open"), ("⌃⌥P", "Reviews"), ("⌃⌥M", "Memo"), ("⌃⌥T", "Translate"), ("⌃⌥L", "Ask Hachi, island"), ("← →", "Tabs, island"), ("↑ ↓", "Move"), ("↩", "Open row"), ("⌘C", "Copy link"), ("1 2 3", "Filters"),
        ("P", "Reviews, island"), ("W", "Worktrees"), ("M", "Memo"), ("K", "Keys"), ("C 1–9", "Chrome"), ("F", "Finder"), ("S", "Shoji"), ("R", "Refresh"),
        ("⌘,", "Settings"), ("Esc", "Close"),
    ].map { KeyGroup.Key(caps: $0.0, label: $0.1) })
}
