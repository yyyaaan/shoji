import Foundation

/// Shoji's options live in Shoji's defaults but are edited in Settings, the dog's window. The dog writes them there (for a Shoji
/// not running) and posts `changed` with the values, which a running Shoji applies; Shoji publishes what the window shows.
enum ShojiOptions {
    static let hachiOnFinish = "hachiOnFinish"
    static let notifyWhenAway = "notifyWhenAway"
    /// What opens a clicked .md link: an app's bundle ID, `mdv`, or empty for the Mac's default app.
    static let markdownApp = "markdownApp"
    static let mdv = "mdv"
    /// Whole days unused before an agent is put to sleep; 0 is never.
    static let sleepAfterDays = "sleepAfterDays"
    static let sleepDaysRange = 0...365
    static let markdownReaderFound = "markdownReaderFound"
    static let notificationsDenied = "notificationsDenied"
    /// The command line ⌘L runs with the question as its last argument. A string, empty until set.
    static let hachiCommand = "hachiCommand"
    static let claudeContainerHooks = "claudeContainerHooks"
    static let codexContainerHooks = "codexContainerHooks"

    static let defaults: [String: Bool] = [hachiOnFinish: true, notifyWhenAway: true]

    /// Three days, so a weekend away doesn't put everything to sleep. Until set, 0 if the on/off option before it was off.
    static func sleepAfterDays(in defaults: UserDefaults?) -> Int {
        let days = defaults?.object(forKey: sleepAfterDays) as? Int ?? (defaults?.object(forKey: "sleepsIdleAgents") as? Bool == false ? 0 : 3)
        return clampedSleepDays(days)
    }

    static func clampedSleepDays(_ days: Int) -> Int { min(max(days, sleepDaysRange.lowerBound), sleepDaysRange.upperBound) }

    /// Until chosen, what the on/off option before it (`readsMarkdownWithMdv`) said.
    static func markdownApp(in defaults: UserDefaults?) -> String {
        defaults?.string(forKey: markdownApp) ?? (defaults?.bool(forKey: "readsMarkdownWithMdv") == true ? mdv : "")
    }

    /// Dog to Shoji: `userInfo` holds the changed options, or nothing to ask for `published`; the object is Shoji's bundle ID.
    static let changed = Notification.Name("fi.yan.shoji.optionsChanged")
    /// Shoji to the dog: `userInfo` holds `markdownReaderFound` and `notificationsDenied`; the object is Shoji's bundle ID.
    static let published = Notification.Name("fi.yan.shoji.optionsPublished")

    /// The values travel in the notification: one process's defaults can lag another's write.
    static func post(_ name: Notification.Name, _ values: [String: Any], shojiID: String) {
        DistributedNotificationCenter.default().postNotificationName(name, object: shojiID, userInfo: values, deliverImmediately: true)
    }
}
