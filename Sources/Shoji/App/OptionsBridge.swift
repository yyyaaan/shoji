import AppKit

/// Shoji's half of `ShojiOptions`: applies the options Settings changes and publishes what Settings shows.
@MainActor
enum OptionsBridge {
    private static var shojiID: String { Bundle.main.bundleIdentifier ?? "" }

    static func listen(store: ThreadStore, notifier: Notifier?) {
        // Rewritten each launch, so Settings copies this build's hooks.
        UserDefaults.standard.set(ContainerHooks.claudeSettings, forKey: ShojiOptions.claudeContainerHooks)
        UserDefaults.standard.set(ContainerHooks.codexConfig, forKey: ShojiOptions.codexContainerHooks)
        DistributedNotificationCenter.default().addObserver(forName: ShojiOptions.changed, object: shojiID, queue: .main) { note in
            let values = (note.userInfo ?? [:]).reduce(into: [String: Bool]()) { if let key = $1.key as? String { $0[key] = $1.value as? Bool } }
            let texts = [ShojiOptions.hachiCommand, ShojiOptions.markdownApp].reduce(into: [String: String]()) { $0[$1] = note.userInfo?[$1] as? String }
            let asksState = note.userInfo?.isEmpty != false
            let sleepDays = note.userInfo?[ShojiOptions.sleepAfterDays] as? Int
            MainActor.assumeIsolated {
                if let sleepDays {
                    store.sleepAfterDays = ShojiOptions.clampedSleepDays(sleepDays)
                    UserDefaults.standard.set(store.sleepAfterDays, forKey: ShojiOptions.sleepAfterDays)
                }
                for (key, text) in texts { UserDefaults.standard.set(text, forKey: key) }
                // No values: Settings came forward and asks for a fresh state (a no undone in System Settings).
                if asksState { notifier?.refreshPermission() }
                for (key, value) in values {
                    switch key {
                    case ShojiOptions.hachiOnFinish: store.hachiOnFinish = value
                    case ShojiOptions.notifyWhenAway: notifier?.setOn(value)
                    default: break
                    }
                }
            }
        }
    }

    static func publish(_ key: String, _ value: Bool) {
        UserDefaults.standard.set(value, forKey: key)
        let state = [ShojiOptions.markdownReaderFound, ShojiOptions.notificationsDenied].reduce(into: [String: Bool]()) {
            $0[$1] = UserDefaults.standard.bool(forKey: $1)
        }
        ShojiOptions.post(ShojiOptions.published, state, shojiID: shojiID)
    }
}
