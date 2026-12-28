import AppKit
import UniformTypeIdentifiers

/// An app the user can pick in Settings to open something with, known by its bundle ID.
struct InstalledApp: Identifiable, Hashable {
    let id: String
    let name: String

    init?(_ url: URL) {
        guard let id = Bundle(url: url)?.bundleIdentifier else { return nil }
        self.id = id
        name = FileManager.default.displayName(atPath: url.path(percentEncoded: false)).replacing(/\.app$/, with: "")
    }

    init?(id: String) {
        guard let url = Self.url(id) else { return nil }
        self.init(url)
    }

    /// Asked anew each time: the dog runs for weeks, and apps come and go.
    static func openingMarkdown() -> [InstalledApp] {
        UTType(filenameExtension: "md").map { listed(NSWorkspace.shared.urlsForApplications(toOpen: $0)) } ?? []
    }

    static func browsers() -> [InstalledApp] {
        URL(string: "https://example.com").map { listed(NSWorkspace.shared.urlsForApplications(toOpen: $0)) } ?? []
    }

    /// By name. Only the Applications folders and macOS's own (Safari lives under /System/Volumes/Preboot): Launch Services
    /// also lists test browsers in caches and apps inside other apps.
    private static func listed(_ urls: [URL]) -> [InstalledApp] {
        let folders = ["/Applications/", "/System/", NSHomeDirectory() + "/Applications/"]
        var seen = Set<String>()
        return urls
            .filter { app in
                let path = app.path(percentEncoded: false)
                return folders.contains(where: path.hasPrefix) && !path.contains(".app/Contents/")
            }
            .compactMap(InstalledApp.init)
            .filter { seen.insert($0.id).inserted }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private static func url(_ id: String) -> URL? {
        id.isEmpty ? nil : NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
    }

    /// The Mac's default app opens it with an empty ID, or when the app is gone or won't start.
    static func open(_ url: URL, in id: String) {
        guard let app = Self.url(id) else { NSWorkspace.shared.open(url); return }
        NSWorkspace.shared.open([url], withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration()) { @Sendable _, error in
            if error != nil { DispatchQueue.main.async { NSWorkspace.shared.open(url) } }
        }
    }

    /// `otherwise` runs when the app is gone or won't start.
    static func launch(_ id: String, otherwise: @escaping @MainActor @Sendable () -> Void) {
        guard let app = url(id) else { return DispatchQueue.main.async { otherwise() } }
        NSWorkspace.shared.openApplication(at: app, configuration: NSWorkspace.OpenConfiguration()) { @Sendable _, error in
            if error != nil { DispatchQueue.main.async { otherwise() } }
        }
    }
}
