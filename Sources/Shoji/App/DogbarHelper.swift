import AppKit

/// The menu bar dog: its own process in Shoji.app, so it outlives Shoji's ⌘Q. Login starts it from a LaunchAgent.
@MainActor
enum DogbarHelper {
    static let bundleURL = Bundle.main.bundleURL.appending(path: "Contents/Library/LoginItems/Dogbar.app", directoryHint: .isDirectory)
    private static var dogID: String? { Bundle(url: bundleURL)?.bundleIdentifier }
    private static var quitsDog = false

    static func start() {
        listenForQuitAll()
        // Release only, so a Debug Shoji never adds a second dog.
        #if !DEBUG
        guard let dogID, NSRunningApplication.runningApplications(withBundleIdentifier: dogID).isEmpty else { return }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        NSWorkspace.shared.openApplication(at: bundleURL, configuration: configuration)
        #endif
    }

    /// Starts the dog first if needed.
    static func openSettings() {
        guard let dogID else { return }
        if NSRunningApplication.runningApplications(withBundleIdentifier: dogID).isEmpty {
            let configuration = NSWorkspace.OpenConfiguration()
            configuration.arguments = ["--settings"]
            NSWorkspace.shared.openApplication(at: bundleURL, configuration: configuration)
        } else {
            DistributedNotificationCenter.default().postNotificationName(.init("dev.dogbar.openSettings"), object: dogID, deliverImmediately: true)
        }
    }

    /// The dog's Quit: Shoji quits as usual (asking when busy) and takes the dog only if it does.
    private static func listenForQuitAll() {
        DistributedNotificationCenter.default().addObserver(forName: .init("fi.yan.shoji.quitAll"), object: Bundle.main.bundleIdentifier, queue: .main) { _ in
            MainActor.assumeIsolated {
                quitsDog = true
                NSApp.terminate(nil)
                // Reached only when the quit was cancelled.
                quitsDog = false
            }
        }
        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated {
                guard quitsDog, let dogID else { return }
                NSRunningApplication.runningApplications(withBundleIdentifier: dogID).forEach { $0.terminate() }
            }
        }
    }
}
