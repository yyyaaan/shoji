import AppKit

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

    static let markdown = forOpening(URL.temporaryDirectory.appending(path: "x.md"), sample: true)
    static let browsers = URL(string: "https://example.com").map { forOpening($0) } ?? []

    /// By name. Only the Applications folders and macOS's own (Safari lives under /System/Volumes/Preboot): Launch Services also lists test browsers in caches and apps inside other apps.
    private static func forOpening(_ url: URL, sample: Bool = false) -> [InstalledApp] {
        // Launch Services answers for a file only if it exists.
        if sample { try? Data().write(to: url) }
        defer { if sample { try? FileManager.default.removeItem(at: url) } }
        let folders = ["/Applications/", "/System/", NSHomeDirectory() + "/Applications/"]
        var seen = Set<String>()
        return NSWorkspace.shared.urlsForApplications(toOpen: url)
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

    /// With an empty ID, or an app no longer installed, the Mac's default app opens it.
    static func open(_ url: URL, in id: String) {
        guard let app = Self.url(id) else { NSWorkspace.shared.open(url); return }
        NSWorkspace.shared.open([url], withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration())
    }

    /// False when it isn't installed.
    static func launch(_ id: String) -> Bool {
        guard let app = url(id) else { return false }
        NSWorkspace.shared.openApplication(at: app, configuration: NSWorkspace.OpenConfiguration())
        return true
    }
}
