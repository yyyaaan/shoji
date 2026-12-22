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
            let hachiCommand = note.userInfo?[ShojiOptions.hachiCommand] as? String
            MainActor.assumeIsolated {
                if let hachiCommand { return UserDefaults.standard.set(hachiCommand, forKey: ShojiOptions.hachiCommand) }
                // No values: Settings came forward and asks for a fresh state (a no undone in System Settings).
                if values.isEmpty { notifier?.refreshPermission() }
                for (key, value) in values {
                    switch key {
                    case ShojiOptions.hachiOnFinish: store.hachiOnFinish = value
                    case ShojiOptions.notifyWhenAway: notifier?.setOn(value)
                    case ShojiOptions.readsMarkdown: UserDefaults.standard.set(value, forKey: key)
                    case ShojiOptions.sleepsIdleAgents:
                        store.sleepsIdleAgents = value
                        UserDefaults.standard.set(value, forKey: key)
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
