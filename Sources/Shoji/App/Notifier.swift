import AppKit
import Observation
import UserNotifications

/// Dock badge and macOS notifications for threads that want you while Shoji's window is out of sight.
@MainActor @Observable
final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    private(set) var isOn: Bool

    @ObservationIgnored private let store: ThreadStore
    /// So only newcomers are announced.
    @ObservationIgnored private var known: Set<UUID>

    init(store: ThreadStore) {
        self.store = store
        isOn = UserDefaults.standard.object(forKey: ShojiOptions.notifyWhenAway) as? Bool ?? true
        known = Set(store.wantingYou.map(\.id))
        super.init()
        UNUserNotificationCenter.current().delegate = self
        if isOn { requestPermission() }
        // Created before NSApp exists, so the Dock badge waits for launch.
        NotificationCenter.default.addObserver(forName: NSApplication.didFinishLaunchingNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.observe() }
        }
        NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshPermission() }
        }
    }

    func setOn(_ isOn: Bool) {
        self.isOn = isOn
        UserDefaults.standard.set(isOn, forKey: ShojiOptions.notifyWhenAway)
        if isOn { requestPermission() }
    }

    private func observe() {
        let waiting = withObservationTracking {
            store.wantingYou
        } onChange: { [weak self] in
            Task { @MainActor in self?.observe() }
        }
        update(waiting)
    }

    private func update(_ waiting: [ShojiThread]) {
        NSApp.dockTile.badgeLabel = waiting.isEmpty ? nil : "\(waiting.count)"
        let ids = Set(waiting.map(\.id))
        let seen = known.subtracting(ids)
        if !seen.isEmpty {
            UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: seen.map(\.uuidString))
        }
        if isOn, !isInSight {
            for thread in waiting where !known.contains(thread.id) { post(thread) }
        }
        known = ids
    }

    /// In Split View beside an editor Shoji isn't the active app, but Hachi is right there.
    private var isInSight: Bool {
        NSApp.windows.contains { !($0 is NSPanel) && $0.isVisible && $0.occlusionState.contains(.visible) }
    }

    /// Keyed by thread, so a newer one replaces it.
    private func post(_ thread: ShojiThread) {
        let activity = store.activity(for: thread.id)
        let content = UNMutableNotificationContent()
        content.title = store.name(of: thread)
        content.body = activity.status == .needsYou ? activity.detail ?? activity.status.label : activity.status.label
        content.sound = activity.status == .needsYou ? .default : nil
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: thread.id.uuidString, content: content, trigger: nil))
    }

    private func requestPermission() {
        Task {
            _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
            refreshPermission()
        }
    }

    /// Settings shows a link to System Settings instead of the toggle after a no.
    private func refreshPermission() {
        Task {
            let denied = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied
            OptionsBridge.publish(ShojiOptions.notificationsDenied, denied)
        }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard let id = UUID(uuidString: response.notification.request.identifier) else { return }
        await open(id)
    }

    /// In front, Hachi shows it already.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        []
    }

    private func open(_ id: UUID) {
        NSApp.activate()
        store.open(id)
    }
}
