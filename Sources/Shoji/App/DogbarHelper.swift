import AppKit

/// The menu bar dog ships inside Shoji.app as its own process, so it keeps running after Shoji quits.
/// It starts at login from the LaunchAgent `scripts/package.sh --install` writes.
@MainActor
enum DogbarHelper {
    static let bundleURL = Bundle.main.bundleURL.appending(path: "Contents/Library/LoginItems/Dogbar.app", directoryHint: .isDirectory)
    private static var dogID: String? { Bundle(url: bundleURL)?.bundleIdentifier }
    private static var quitsDog = false

    static func start() {
        listenForQuitAll()
        // Release only, so a Debug Shoji beside the installed one never adds a second dog.
        #if !DEBUG
        guard let dogID, NSRunningApplication.runningApplications(withBundleIdentifier: dogID).isEmpty else { return }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        NSWorkspace.shared.openApplication(at: bundleURL, configuration: configuration)
        #endif
    }

    /// The dog's Quit asks Shoji to quit as usual (asking when busy); only a quit that goes through takes the dog.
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
