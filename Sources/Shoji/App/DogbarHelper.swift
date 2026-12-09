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
        guard let dogID else { return }
        // A dog started before this copy was installed (a DMG or hand update) still runs the old code: replace it.
        let installed = (try? bundleURL.appending(path: "Contents/MacOS/Dogbar").resourceValues(forKeys: [.attributeModificationDateKey]))?.attributeModificationDate
        let running = NSRunningApplication.runningApplications(withBundleIdentifier: dogID)
        let stale = running.first { dog in
            guard let installed, let started = started(dog) else { return false }
            return started < installed.addingTimeInterval(-5)
        }
        if let stale {
            let center = NSWorkspace.shared.notificationCenter
            let once = Once()
            once.observer = center.addObserver(forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main) { note in
                guard (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.processIdentifier == stale.processIdentifier else { return }
                if let observer = once.observer { center.removeObserver(observer) }
                MainActor.assumeIsolated { launch() }
            }
            stale.terminate()
        } else if running.isEmpty {
            launch()
        }
        #endif
    }

    /// `launchDate` is nil for a dog launchd started (not through Launch Services), so the process's own start time.
    private static func started(_ dog: NSRunningApplication) -> Date? {
        if let date = dog.launchDate { return date }
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(dog.processIdentifier, PROC_PIDTBSDINFO, 0, &info, size) == size else { return nil }
        return Date(timeIntervalSince1970: TimeInterval(info.pbi_start_tvsec))
    }

    /// Holds a one-shot observer so it can remove itself.
    private final class Once: @unchecked Sendable {
        var observer: (any NSObjectProtocol)?
    }

    private static func launch() {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        NSWorkspace.shared.openApplication(at: bundleURL, configuration: configuration)
    }

    /// Starts the dog first if needed.
    static func openSettings() {
        guard let dogID else { return }
        if NSRunningApplication.runningApplications(withBundleIdentifier: dogID).isEmpty {
            let configuration = NSWorkspace.OpenConfiguration()
            configuration.arguments = ["--settings"]
            NSWorkspace.shared.openApplication(at: bundleURL, configuration: configuration)
        } else {
            // macOS lets the dog come forward only if the active app yields to it.
            NSApp.yieldActivation(toApplicationWithBundleIdentifier: dogID)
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
