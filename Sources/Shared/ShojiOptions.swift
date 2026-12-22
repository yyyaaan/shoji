import Foundation

/// Shoji's options live in Shoji's defaults but are edited in Settings, the dog's window. The dog writes them there (for a Shoji
/// not running) and posts `changed` with the values, which a running Shoji applies; Shoji publishes what the window shows.
enum ShojiOptions {
    static let hachiOnFinish = "hachiOnFinish"
    static let notifyWhenAway = "notifyWhenAway"
    static let readsMarkdown = "readsMarkdownWithMdv"
    static let sleepsIdleAgents = "sleepsIdleAgents"
    static let markdownReaderFound = "markdownReaderFound"
    static let notificationsDenied = "notificationsDenied"
    /// The folder the Ask box's Claude runs in; its `CLAUDE.md`, settings and skills are the setup. A string, unset until chosen.
    static let askFolder = "askFolder"
    static let claudeContainerHooks = "claudeContainerHooks"
    static let codexContainerHooks = "codexContainerHooks"

    static let defaults: [String: Bool] = [hachiOnFinish: true, notifyWhenAway: true, readsMarkdown: false, sleepsIdleAgents: true]

    /// Dog to Shoji: `userInfo` holds the changed options, or nothing to ask for `published`; the object is Shoji's bundle ID.
    static let changed = Notification.Name("fi.yan.shoji.optionsChanged")
    /// Shoji to the dog: `userInfo` holds `markdownReaderFound` and `notificationsDenied`; the object is Shoji's bundle ID.
    static let published = Notification.Name("fi.yan.shoji.optionsPublished")

    /// The values travel in the notification: one process's defaults can lag another's write.
    static func post(_ name: Notification.Name, _ values: [String: Any], shojiID: String) {
        DistributedNotificationCenter.default().postNotificationName(name, object: shojiID, userInfo: values, deliverImmediately: true)
    }
}
