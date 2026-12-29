import Foundation

/// A hosted shell, persisted in `threads.json`. Not `Thread`, which would shadow Foundation's.
struct ShojiThread: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    /// Given by the user; without one the thread goes by its folder's name (`ThreadStore.name(of:)`).
    var title: String?
    /// Where the shell last was; a relaunch starts there.
    var folder: String
    /// Cards between two bars on the shelf share a group; the numbers only order groups and cards.
    var group: Int
    var order: Int
    /// The agent session running in the thread; a relaunch resumes it with `resumeAgent`'s CLI.
    var resumeId: String?
    /// That session's last topic (`ThreadActivity.topic`), kept so its card has a name before the agent is back. Never without `resumeId`.
    var topic: String?
    /// Kept apart from `command`, which a relaunch or a dead shell clears while the session stays resumable.
    var resumeAgent: Agent?
    /// The command running when Shoji last saved; a relaunch leaves it at the prompt, ready to run again.
    var command: String?
    /// Text size levels away from the other terminals (⌥⌘+ / ⌥⌘−); nil when the same.
    var textSteps: Int?
    /// A narrow shelf card, status and name only; nil when full size.
    var isMini: Bool?
    /// The user's card group besides the default (nil); `group` is the bars'.
    var mark: CardMark?
    /// Put to sleep after `ThreadStore.sleepAfter` unused: a launch leaves its resume at the prompt instead of running it.
    var isAsleep: Bool?
    /// When the user or its agent last did something here, to the nearest `ThreadStore.activeStep`.
    var lastActive: Date?

    init(
        id: UUID = UUID(),
        title: String? = nil,
        folder: String = "~",
        group: Int = 0,
        order: Int = 0,
        resumeId: String? = nil,
        topic: String? = nil,
        resumeAgent: Agent? = nil,
        command: String? = nil,
        textSteps: Int? = nil,
        isMini: Bool? = nil,
        mark: CardMark? = nil,
        isAsleep: Bool? = nil,
        lastActive: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.folder = folder
        self.group = group
        self.order = order
        self.resumeId = resumeId
        self.topic = topic
        self.resumeAgent = resumeAgent
        self.command = command
        self.textSteps = textSteps
        self.isMini = isMini
        self.mark = mark
        self.isAsleep = isAsleep
        self.lastActive = lastActive
    }

    /// The agent's own resume; files from before `resumeAgent` fall back to the saved command, then Claude.
    var resumeCommand: String? {
        resumeId.map {
            (resumeAgent ?? Agent(commandLine: command ?? "")) == .codex ? "codex resume \($0.shellQuoted)" : "claude --resume \($0.shellQuoted)"
        }
    }

    /// What an unnamed thread goes by.
    var folderName: String { (displayFolder as NSString).lastPathComponent }
    var displayFolder: String { (folder as NSString).abbreviatingWithTildeInPath }
}

/// Mountain cards have no number keys.
enum CardMark: String, Codable, CaseIterable, Sendable {
    case moon, mountain

    var title: String { rawValue.capitalized }
    var symbol: String { self == .moon ? "moon" : "mountain.2" }
}
