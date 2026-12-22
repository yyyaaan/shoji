import OSLog
import SwiftUI

@main
struct ShojiApp: App {
    @State private var store: ThreadStore
    @State private var sessions: TerminalSessions
    @State private var scratchpad: Scratchpad
    @State private var askHachi: AskHachi
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    private let hookServer: HookServer?

    /// Unit tests and previews host the app binary; they must not spawn shells or take the socket.
    private static let isHeadless = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        || ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"

    /// Debug builds get their own folder, so a dev build never touches the installed app's threads or socket.
    private static var supportFolder: URL { SharedFiles.folder }

    init() {
        let store: ThreadStore
        if Self.isHeadless {
            store = ThreadStore(threads: [])
        } else {
            let fileURL = Self.supportFolder.appending(path: "threads.json")
            let saved = ThreadFile.load(from: fileURL)
            store = ThreadStore(threads: saved?.threads ?? [], layout: saved?.layout ?? PaneLayout(), fileURL: fileURL)
            store.hachiOnFinish = UserDefaults.standard.object(forKey: ShojiOptions.hachiOnFinish) as? Bool ?? true
            store.sleepsIdleAgents = UserDefaults.standard.object(forKey: ShojiOptions.sleepsIdleAgents) as? Bool ?? true
            // Before the first launches, so an agent forgotten across a relaunch isn't resumed only to be stopped.
            store.putForgottenAgentsToSleep()
        }
        if !Self.isHeadless { SharedFiles.prepareMemo() }
        let scratchpad = Scratchpad(fileURL: Self.isHeadless ? nil : SharedFiles.memo)
        if !Self.isHeadless { scratchpad.watch() }
        _scratchpad = State(initialValue: scratchpad)
        if !Self.isHeadless {
            NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated {
                    store.saveNow()
                    scratchpad.saveNow()
                }
            }
        }
        let socketPath = Self.isHeadless ? "" : Self.supportFolder.appending(path: "hook.sock").path(percentEncoded: false)
        hookServer = Self.isHeadless ? nil : Self.startHookServer(at: socketPath, feeding: store)
        _store = State(initialValue: store)
        let context = LaunchContext.current(socketPath: socketPath, supportFolder: Self.isHeadless ? FileManager.default.temporaryDirectory : Self.supportFolder)
        let sessions = TerminalSessions(store: store, context: context)
        _sessions = State(initialValue: sessions)
        let askHachi = AskHachi(store: store, environment: context.commandEnvironment, defaults: Self.isHeadless ? nil : .standard)
        _askHachi = State(initialValue: askHachi)
        if !Self.isHeadless {
            DogbarHelper.start()
            // A command still running would outlive Shoji and its time limit.
            NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { askHachi.close() }
            }
            // The listener's block keeps the notifier alive.
            OptionsBridge.listen(store: store, notifier: Notifier(store: store))
            AppDelegate.store = store
            AppDelegate.sessions = sessions
            sessions.lookForMarkdownReader()
            Task { @MainActor in
                while true {
                    try? await Task.sleep(for: .seconds(15 * 60))
                    sessions.putForgottenAgentsToSleep()
                }
            }
        }
    }

    var body: some Scene {
        Window("Shoji", id: "main") {
            MainView()
                .environment(store)
                .environment(sessions)
                .environment(scratchpad)
                .environment(askHachi)
                .onChange(of: store.threads.map(\.id), initial: true) { sessions.sync() }
                .onChange(of: store.hachiOnFinish) { _, isOn in
                    if !Self.isHeadless { UserDefaults.standard.set(isOn, forKey: ShojiOptions.hachiOnFinish) }
                }
        }
        .defaultSize(width: 1360, height: 860)
        .windowResizability(.contentMinSize)
        .windowStyle(.hiddenTitleBar)
        .windowBackgroundDragBehavior(.enabled)
        .commands { ShojiCommands(store: store, sessions: sessions, scratchpad: scratchpad, askHachi: askHachi) }
    }

    private static func startHookServer(at path: String, feeding store: ThreadStore) -> HookServer? {
        do {
            return try HookServer(path: path) { message in
                guard let event = StatusEvent(hookMessage: message) else { return }
                Task { @MainActor in store.apply(event) }
            }
        } catch {
            Logger(subsystem: "fi.yan.shoji", category: "status").error("Hook socket unavailable at \(path, privacy: .public): \(error)")
            return nil
        }
    }
}

/// Confirms ⌘Q only when it would stop something.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    static var store: ThreadStore?
    static var sessions: TerminalSessions?

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let store = Self.store else { return .terminateNow }
        var busy = store.busyThreads.map { thread in
            let activity = store.activity(for: thread.id)
            return "\(store.name(of: thread)) — \(activity.status == .running ? thread.command ?? activity.status.label : activity.status.label)"
        }
        if let running = Self.sessions?.popup?.running { busy.append("Quick terminal — \(running)") }
        guard !busy.isEmpty else { return .terminateNow }
        let alert = NSAlert()
        alert.messageText = "Quit Shoji?"
        alert.informativeText = "This stops:\n" + busy.map { "• \($0)" }.joined(separator: "\n")
        alert.addButton(withTitle: "Quit").hasDestructiveAction = true
        alert.addButton(withTitle: "Cancel")
        return alert.runModal() == .alertFirstButtonReturn ? .terminateNow : .terminateCancel
    }
}
