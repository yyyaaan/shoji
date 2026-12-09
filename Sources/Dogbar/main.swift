import Carbon
import Cocoa
import EventKit
import SwiftUI

let linearPageSize = 250
let refreshInterval: TimeInterval = 300
let menuOpenMinAge: TimeInterval = 30
let perQueryLimit = 30
let iconSize: CGFloat = 20
/// Global shortcut that toggles the panel: ⌃⌥D, "D for dog". Shown in the panel footer as a reminder.
let hotKeyCode = UInt32(kVK_ANSI_D), hotKeyModifiers = UInt32(controlKey | optionKey)
let collarTeam = NSColor(red: 0.20, green: 0.80, blue: 0.25, alpha: 1)
let collarMine = NSColor(red: 1.00, green: 0.70, blue: 0.05, alpha: 1)
let iconOpacity: CGFloat = 1.0

struct PR {
    let repo: String, number: Int, title: String, url: String, reviewDecision: String?
    var slug: String { "\(repo)#\(number)" }
    var shortName: String { String(repo.split(separator: "/").last ?? "") }
    var shortTitle: String { title.count > 80 ? String(title.prefix(79)) + "…" : title }
    var chipText: String {
        shortName.lowercased() == primaryRepo ? "\(number)" : "\(shortName) \(number)"
    }
    /// Review state is carried by the chip's fill colour rather than a tick appended to its text.
    /// Only meaningful on your own PRs, so the menu applies it to the `Own` section alone.
    var approvalFill: NSColor? {
        switch reviewDecision {
        case "APPROVED": return .systemGreen
        case "CHANGES_REQUESTED": return .systemRed
        default: return nil
        }
    }
    var approvalMark: String? {
        switch reviewDecision {
        case "APPROVED": return "✓"
        case "CHANGES_REQUESTED": return "✗"
        default: return nil
        }
    }
}

/// The artwork from `dogasset.swift`, decoded once into a known RGBA8 buffer we can walk byte by byte.
nonisolated(unsafe) let dogMaster: NSBitmapImageRep? = {
    guard let data = Data(base64Encoded: dogPNGBase64), let image = NSImage(data: data) else { return nil }
    let side = 256
    func rgba(_ w: Int, _ h: Int) -> NSBitmapImageRep? {
        NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: w * 4, bitsPerPixel: 32)
    }
    guard let full = rgba(side, side), let d = full.bitmapData else { return nil }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: full)
    NSGraphicsContext.current?.imageInterpolation = .high
    image.draw(in: NSRect(x: 0, y: 0, width: side, height: side))
    NSGraphicsContext.restoreGraphicsState()

    // Crop the transparent margin so the dog fills the icon height. Artwork usually arrives with a
    // generous border, and without this the dog itself is only ~70% of `iconSize` and reads small.
    var minX = side, minY = side, maxX = -1, maxY = -1
    for y in 0..<side {
        for x in 0..<side where d[(y * side + x) * 4 + 3] > 25 {
            minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
        }
    }
    guard maxX >= minX else { return full }
    let w = maxX - minX + 1, h = maxY - minY + 1
    guard let crop = rgba(w, h), let c = crop.bitmapData else { return full }
    for y in 0..<h { memcpy(c + y * w * 4, d + ((minY + y) * side + minX) * 4, w * 4) }
    return crop
}()

/// Recolours the line art. The black outline becomes `body` with its darkness as opacity, which drops
/// the pale halo baked into the source. The collar is the only saturated region in the artwork, so
/// saturation alone identifies it — that is why one master image can serve every state. The result
/// cannot be a template image (a template is single-colour), so `body` is chosen per appearance.
func dogImage(body: NSColor, collar: NSColor) -> NSImage? {
    guard let source = dogMaster, let src = source.bitmapData else { return nil }
    let w = source.pixelsWide, h = source.pixelsHigh
    guard let out = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: w * 4, bitsPerPixel: 32), let dst = out.bitmapData
    else { return nil }

    let b = body.usingColorSpace(.deviceRGB) ?? .white
    let c = collar.usingColorSpace(.deviceRGB) ?? .white

    for i in stride(from: 0, to: w * h * 4, by: 4) {
        let a = CGFloat(src[i + 3]) / 255
        if a < 0.01 { dst[i] = 0; dst[i + 1] = 0; dst[i + 2] = 0; dst[i + 3] = 0; continue }
        // the source was drawn premultiplied; undo that to judge the true colour
        let r = min(CGFloat(src[i]) / 255 / a, 1)
        let g = min(CGFloat(src[i + 1]) / 255 / a, 1)
        let bl = min(CGFloat(src[i + 2]) / 255 / a, 1)
        let hi = max(r, max(g, bl)), lo = min(r, min(g, bl))
        let saturation = hi < 0.01 ? 0 : (hi - lo) / hi

        let isCollar = saturation > 0.25
        let colour = isCollar ? c : b
        let alpha = isCollar ? a : a * (1 - hi)
        dst[i]     = UInt8(min(colour.redComponent   * alpha, 1) * 255)
        dst[i + 1] = UInt8(min(colour.greenComponent * alpha, 1) * 255)
        dst[i + 2] = UInt8(min(colour.blueComponent  * alpha, 1) * 255)
        dst[i + 3] = UInt8(min(alpha, 1) * 255)
    }

    // Height is fixed by the menu bar; width follows the trimmed artwork's own aspect ratio.
    let size = NSSize(width: iconSize * CGFloat(w) / CGFloat(h), height: iconSize)
    let image = NSImage(size: size)
    image.addRepresentation(out)
    image.size = size
    // Leaned forward, towards where it looks, with the feet kept on the ground: a shear rather than a rotation,
    // which would have to shrink the dog to fit the menu bar's height.
    let lean: CGFloat = 0.18
    return NSImage(size: NSSize(width: size.width + lean * size.height, height: size.height), flipped: false) { _ in
        let shear = NSAffineTransform()
        shear.transformStruct = NSAffineTransformStruct(m11: 1, m12: 0, m21: -lean, m22: 1, tX: lean * size.height, tY: 0)
        shear.concat()
        image.draw(in: NSRect(origin: .zero, size: size))
        return true
    }
}

// MARK: - Ignore list

let ignorePath = ("~/.config/dogbar/ignore" as NSString).expandingTildeInPath

func loadIgnored() -> Set<String> {
    guard let text = try? String(contentsOfFile: ignorePath, encoding: .utf8) else { return [] }
    return Set(text.split(separator: "\n")
        .map { $0.trimmingCharacters(in: .whitespaces) }
        .filter { !$0.isEmpty && !$0.hasPrefix("#") })
}

func saveIgnored(_ slugs: Set<String>) {
    let dir = (ignorePath as NSString).deletingLastPathComponent
    try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    try? (slugs.sorted().joined(separator: "\n") + "\n").write(toFile: ignorePath, atomically: true, encoding: .utf8)
}

// MARK: - Token

func shell(_ path: String, _ args: [String]) -> String? {
    guard FileManager.default.isExecutableFile(atPath: path) else { return nil }
    let task = Process()
    task.executableURL = URL(fileURLWithPath: path)
    task.arguments = args
    let pipe = Pipe()
    task.standardOutput = pipe
    task.standardError = FileHandle.nullDevice
    guard (try? task.run()) != nil else { return nil }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    task.waitUntilExit()
    guard task.terminationStatus == 0 else { return nil }
    let out = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
    return (out?.isEmpty ?? true) ? nil : out
}

/// Tokens come only from the keychain: generic passwords with service `dogbar`, account `github` or `linear`.
/// Read through `/usr/bin/security`, which created them, so the default ACL lets it read without a prompt.
func keychainToken(_ account: String) -> String? {
    shell("/usr/bin/security", ["find-generic-password", "-s", "dogbar", "-a", account, "-w"])
}

func githubToken() -> String? { keychainToken("github") }

func linearToken() -> String? { keychainToken("linear") }

// MARK: - GitHub

func graphQLString(_ s: String) -> String {
    "\"" + s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
}

func fetchPRs(_ completion: @escaping @Sendable ([[PR]]?, String?) -> Void) {
    guard let token = githubToken() else { return completion(nil, "No GitHub token") }

    let queries = queries
    // An empty query (no team) is left out; its group comes back empty.
    let body = "query {" + queries.enumerated().filter { !$0.element.1.isEmpty }.map {
        """
        q\($0.offset): search(type: ISSUE, query: \(graphQLString($0.element.1)), first: \(perQueryLimit)) {
          nodes { ... on PullRequest { number title url reviewDecision repository { nameWithOwner } } }
        }
        """
    }.joined(separator: " ") + "}"

    var request = URLRequest(url: URL(string: "https://api.github.com/graphql")!)
    request.httpMethod = "POST"
    request.timeoutInterval = 20
    request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.httpBody = try? JSONSerialization.data(withJSONObject: ["query": body])

    URLSession.shared.dataTask(with: request) { data, response, error in
        if let error { return completion(nil, error.localizedDescription) }
        if let code = (response as? HTTPURLResponse)?.statusCode, code != 200 {
            return completion(nil, "GitHub returned HTTP \(code)")
        }
        guard let data, let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return completion(nil, "Unreadable response")
        }
        if let errors = json["errors"] as? [[String: Any]], let message = errors.first?["message"] as? String {
            return completion(nil, message)
        }
        guard let payload = json["data"] as? [String: Any] else { return completion(nil, "No data in response") }

        completion((0..<queries.count).map { index in
            let nodes = (payload["q\(index)"] as? [String: Any])?["nodes"] as? [[String: Any]] ?? []
            return nodes.compactMap { node in
                guard let number = node["number"] as? Int, let title = node["title"] as? String,
                      let url = node["url"] as? String,
                      let repo = (node["repository"] as? [String: Any])?["nameWithOwner"] as? String
                else { return nil }
                return PR(repo: repo, number: number, title: title, url: url,
                          reviewDecision: node["reviewDecision"] as? String)
            }
        }, nil)
    }.resume()
}

// MARK: - Linear

/// What dogbar shows from Linear: inbox pressure and assigned workload. One request, five numbers.
// MARK: - Worktrees

struct Worktree {
    let repo: String, branch: String, path: String

    /// Linear branch names start with the issue key, e.g. `dev-5311-mobile-note`; its number becomes the chip.
    private var key: (id: String, rest: String)? {
        guard let m = branch.firstMatch(of: #/^[a-z]+-(\d+)-(.+)$/#) else { return nil }
        return (String(m.1), String(m.2).replacingOccurrences(of: "-", with: " "))
    }
    var chipText: String? {
        let id = key?.id
        guard repo != primaryRepo else { return id }
        return [repo, id].compactMap { $0 }.joined(separator: " ")
    }
    var title: String {
        let t = key?.rest ?? branch
        return t.count > 80 ? String(t.prefix(79)) + "…" : t
    }
}

/// A worktree folder holds a `.git` file pointing back at its hub. Branches with a slash (`fix/waf-…`)
/// nest a level deeper, so folders are descended until one has `.git`.
func listWorktrees() -> [Worktree] {
    let fm = FileManager.default
    func branches(_ dir: String, _ prefix: String, _ depth: Int) -> [String] {
        guard depth > 0 else { return [] }
        return ((try? fm.contentsOfDirectory(atPath: dir)) ?? []).sorted().flatMap { name -> [String] in
            let path = "\(dir)/\(name)"
            if fm.fileExists(atPath: "\(path)/.git") { return [prefix + name] }
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: path, isDirectory: &isDir), isDir.boolValue else { return [] }
            return branches(path, "\(prefix)\(name)/", depth - 1)
        }
    }
    let worktreesDir = worktreesDir
    guard !worktreesDir.isEmpty else { return [] }
    let repos = (try? fm.contentsOfDirectory(atPath: worktreesDir)) ?? []
    let trees = repos.flatMap { repo in
        branches("\(worktreesDir)/\(repo)", "", 3)
            .map { Worktree(repo: repo, branch: $0, path: "\(worktreesDir)/\(repo)/\($0)") }
    }
    // Newest first. The `.git` file is written once when the worktree is made, so its birth time is the creation time.
    let created = { (tree: Worktree) in
        (try? fm.attributesOfItem(atPath: "\(tree.path)/.git"))?[.creationDate] as? Date ?? .distantPast
    }
    return trees.sorted { created($0) > created($1) }
}

/// Read straight from `HEAD`, no git process: the branch name, a short hash when detached, nil when the folder is
/// not a clone. A linked worktree's `.git` is a file pointing at its real git directory.
func checkedOutBranch(_ path: String) -> String? {
    var gitDir = path + "/.git"
    if let pointer = try? String(contentsOfFile: gitDir, encoding: .utf8), pointer.hasPrefix("gitdir: ") {
        gitDir = pointer.dropFirst(8).trimmingCharacters(in: .whitespacesAndNewlines)
    }
    guard let head = try? String(contentsOfFile: gitDir + "/HEAD", encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)
    else { return nil }
    return head.hasPrefix("ref: refs/heads/") ? String(head.dropFirst(16)) : String(head.prefix(7))
}

/// Commits ahead of and behind the upstream, as of the clone's last fetch; nil without an upstream. Unlike the
/// branch name this needs git itself, so the panel asks for it off the main thread.
func aheadBehind(_ path: String) -> (ahead: Int, behind: Int)? {
    guard let out = shell("/usr/bin/git", ["-C", path, "rev-list", "--left-right", "--count", "HEAD...@{upstream}"])
    else { return nil }
    let counts = out.split(whereSeparator: \.isWhitespace).compactMap { Int($0) }
    return counts.count == 2 ? (counts[0], counts[1]) : nil
}

/// "↑2 ↓6", only the non-zero halves, nil when level.
func syncText(_ sync: (ahead: Int, behind: Int)?) -> String? {
    guard let sync else { return nil }
    let parts = [sync.ahead > 0 ? "↑\(sync.ahead)" : nil, sync.behind > 0 ? "↓\(sync.behind)" : nil].compactMap { $0 }
    return parts.isEmpty ? nil : parts.joined(separator: " ")
}

enum Editor: String, CaseIterable {
    case zed, zedThread = "zed-thread", code
    var name: String { [.zed: "Zed", .zedThread: "Zed thread", .code: "VS Code"][self]! }
    /// launchd has no user PATH, so the CLIs are probed at their known locations.
    var cli: [String] {
        self == .code
            ? ["/usr/local/bin/code", "/opt/homebrew/bin/code",
               "/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code"]
            : ["/opt/homebrew/bin/zed", "/usr/local/bin/zed"]
    }
    var app: String { self == .code ? "Visual Studio Code" : "Zed" }
    /// `-n` asks for a new window instead of joining the frontmost one. A bare `zed <dir>` follows Zed's own
    /// `cli_default_open_behavior`, set to add the folder to the current window's threads sidebar.
    var flags: [String] { self == .zedThread ? [] : ["-n"] }

    static var current: Editor {
        get { UserDefaults.standard.string(forKey: "editor").flatMap(Editor.init) ?? .zed }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "editor") }
    }

    func open(_ path: String) {
        let task = Process()
        if let cli = cli.first(where: FileManager.default.isExecutableFile(atPath:)) {
            task.executableURL = URL(fileURLWithPath: cli)
            task.arguments = flags + [path]
        } else {
            task.executableURL = URL(fileURLWithPath: "/usr/bin/open")
            task.arguments = flags.isEmpty ? ["-a", app, path] : ["-na", app, "--args"] + flags + [path]
        }
        task.standardOutput = FileHandle.nullDevice
        task.standardError = FileHandle.nullDevice
        try? task.run()
    }
}

enum Browser: String, CaseIterable {
    case system, edge, chrome, safari
    var name: String { ["System browser", "Edge", "Chrome", "Safari"][Self.allCases.firstIndex(of: self)!] }
    var bundleID: String? {
        switch self {
        case .system: nil
        case .edge: "com.microsoft.edgemac"
        case .chrome: "com.google.Chrome"
        case .safari: "com.apple.Safari"
        }
    }
    var appURL: URL? { bundleID.flatMap { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) } }
    var installed: Bool { self == .system || appURL != nil }

    static var current: Browser {
        get { UserDefaults.standard.string(forKey: "browser").flatMap(Browser.init) ?? .system }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "browser") }
    }

    /// An uninstalled choice falls back to the system default rather than failing silently.
    func open(_ url: URL) {
        guard let app = appURL else { NSWorkspace.shared.open(url); return }
        NSWorkspace.shared.open([url], withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration())
    }
}

// MARK: - Chrome profiles

/// macOS guards Chrome's data folder from other apps, and a self-built binary would be re-prompted after every
/// rebuild, so dogbar never reads it. `sync-chrome-profiles`, run once in a terminal, copies just the profile
/// names here as `<profile directory>\t<name>` lines.
/// The memo is one plain Markdown file, so it can also be opened, grepped or backed up like any other.
let memoPath = ("~/.config/dogbar/memo.md" as NSString).expandingTildeInPath

func loadMemo() -> String { (try? String(contentsOfFile: memoPath, encoding: .utf8)) ?? "" }

func saveMemo(_ text: String) {
    try? FileManager.default.createDirectory(atPath: (memoPath as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
    try? text.write(toFile: memoPath, atomically: true, encoding: .utf8)
}

let chromeProfilesPath = ("~/.config/dogbar/chrome-profiles" as NSString).expandingTildeInPath

struct ChromeProfile: Hashable {
    let directory: String, name: String

    /// `-n` starts a new Chrome instance request, which Chrome hands to the running one as a window in that profile.
    func launch() {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        task.arguments = ["-na", "Google Chrome", "--args", "--profile-directory=\(directory)"]
        try? task.run()
    }
}

func loadChromeProfiles() -> [ChromeProfile] {
    guard let text = try? String(contentsOfFile: chromeProfilesPath, encoding: .utf8) else { return [] }
    return text.split(separator: "\n").compactMap { line in
        let parts = line.split(separator: "\t", maxSplits: 1).map(String.init)
        return parts.count == 2 ? ChromeProfile(directory: parts[0], name: parts[1]) : nil
    }
}

struct LinearStatus {
    var unread = 0, snoozed = 0, started = 0, todo = 0, backlog = 0
}

/// `notificationsUnreadCount` is a dedicated scalar. Snoozed has no such field and `NotificationFilter`
/// cannot filter or order by `snoozedUntilAt`, so it is counted client side from the most recently
/// updated page — a floor rather than a guaranteed total once history is deeper than that page.
/// Issue counts have no scalar either, but `IssueFilter` does filter server side, so the aliases below
/// return only the matching issues and counting their ids is exact.
func fetchLinear(_ completion: @escaping @Sendable (LinearStatus?, String?) -> Void) {
    guard let token = linearToken() else { return completion(nil, nil) }

    func assigned(_ stateType: String) -> String {
        "issues(filter: { assignee: { isMe: { eq: true } }, state: { type: { eq: \"\(stateType)\" } } }, " +
        "first: \(linearPageSize)) { nodes { id } }"
    }
    let body = """
    query {
      notificationsUnreadCount
      notifications(first: \(linearPageSize), orderBy: updatedAt) { nodes { snoozedUntilAt } }
      started: \(assigned("started"))
      todo: \(assigned("unstarted"))
      backlog: \(assigned("backlog"))
    }
    """

    var request = URLRequest(url: URL(string: "https://api.linear.app/graphql")!)
    request.httpMethod = "POST"
    request.timeoutInterval = 20
    // A Linear personal API key goes in Authorization verbatim, with no Bearer prefix.
    request.setValue(token, forHTTPHeaderField: "Authorization")
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.httpBody = try? JSONSerialization.data(withJSONObject: ["query": body])

    URLSession.shared.dataTask(with: request) { data, response, error in
        if let error { return completion(nil, error.localizedDescription) }
        let json = data.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]
        // Linear answers a bad query with 400 and the reason in the body, so read the body first.
        if let errors = json?["errors"] as? [[String: Any]], let message = errors.first?["message"] as? String {
            return completion(nil, message)
        }
        if let code = (response as? HTTPURLResponse)?.statusCode, code != 200 {
            return completion(nil, "Linear returned HTTP \(code)")
        }
        guard let payload = json?["data"] as? [String: Any],
              let unread = payload["notificationsUnreadCount"] as? Int
        else { return completion(nil, "Unreadable Linear response") }

        func count(_ alias: String) -> Int {
            ((payload[alias] as? [String: Any])?["nodes"] as? [[String: Any]])?.count ?? 0
        }
        func parse(_ text: String) -> Date? {
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = formatter.date(from: text) { return date }
            formatter.formatOptions = [.withInternetDateTime]
            return formatter.date(from: text)
        }
        let nodes = (payload["notifications"] as? [String: Any])?["nodes"] as? [[String: Any]] ?? []
        let now = Date()
        let snoozed = nodes.filter {
            guard let text = $0["snoozedUntilAt"] as? String, let until = parse(text) else { return false }
            return until > now
        }.count

        completion(LinearStatus(unread: unread, snoozed: snoozed,
                                started: count("started"), todo: count("todo"), backlog: count("backlog")), nil)
    }.resume()
}

// MARK: - Calendar

/// EventKit sees every calendar in Calendar.app, Google ones included. macOS asks once and ties the answer to
/// the code signature, which is why the build signs with the `dogbar` certificate: ad-hoc would reset it.
nonisolated(unsafe) let calendarStore = EKEventStore()
let meetingLookahead: TimeInterval = 24 * 3600
/// A meeting stays "next" this long after it starts, so the reminder does not vanish just as you might be late.
let meetingGrace: TimeInterval = 5 * 60

struct Meeting {
    let title: String, start: Date
    /// Its place among the meetings since midnight, which is what the rotating countdown counts on.
    var ordinal = 0
}

func nextMeeting(after now: Date = Date()) -> Meeting? {
    guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else { return nil }
    // From midnight rather than now, so the meetings already past give the next one its ordinal.
    let from = min(Calendar.current.startOfDay(for: now), now - meetingGrace)
    let meetings = calendarStore.events(matching: calendarStore.predicateForEvents(withStart: from, end: now + meetingLookahead, calendars: nil))
        .filter {
            !$0.isAllDay && $0.status != .canceled && $0.startDate >= from
                && $0.attendees?.first(where: \.isCurrentUser)?.participantStatus != .declined
        }
        .sorted { $0.startDate < $1.startDate }
    guard let index = meetings.firstIndex(where: { $0.startDate > now - meetingGrace }) else { return nil }
    return Meeting(title: meetings[index].title ?? "Untitled", start: meetings[index].startDate, ordinal: index)
}

/// "now", "25 min", "1 h 20 min", and whole hours from 5 h on, where minutes stop mattering. Rounded up below an hour so a
/// meeting never reads as starting sooner than it does.
func untilText(_ date: Date, from now: Date = Date()) -> String {
    let minutes = Int((date.timeIntervalSince(now) / 60).rounded(.up))
    if minutes <= 0 { return "now" }
    if minutes < 60 { return "\(minutes) min" }
    if minutes >= 300 { return "\(minutes / 60) h" }
    return "\(minutes / 60) h" + (minutes % 60 > 0 ? " \(minutes % 60) min" : "")
}

/// The countdown's stages: shown from 20 minutes out in the menu bar's ink, green from 10, amber from 2 and on
/// through the grace minutes after the start. The meeting tile takes the same colours.
enum MeetingStage {
    case heads, soon, now

    init?(_ meeting: Meeting?, now: Date = Date()) {
        guard let meeting else { return nil }
        let left = meeting.start.timeIntervalSince(now)
        if left > 20 * 60 { return nil }
        self = left > 10 * 60 ? .heads : left > 2 * 60 ? .soon : .now
    }

    /// Nil for the first stage, which is drawn in the menu bar's own ink.
    var color: NSColor? { self == .heads ? nil : self == .soon ? collarTeam : collarMine }
}

/// The countdown drawn beside the dog, chosen in the footer's settings menu. Rotate hands each meeting the next
/// design in turn, by its place in the day, so one meeting keeps its design for the whole countdown.
enum Countdown: String, CaseIterable {
    case bone, paws, ball, rotate
    var name: String { ["Filling bone", "Paw prints", "Ball", "Rotate per meeting"][Self.allCases.firstIndex(of: self)!] }

    static var current: Countdown {
        get { UserDefaults.standard.string(forKey: "countdown").flatMap(Countdown.init) ?? .rotate }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "countdown") }
    }

    func image(for meeting: Meeting, ink: NSColor, now: Date = Date()) -> NSImage? {
        guard let stage = MeetingStage(meeting, now: now) else { return nil }
        let left = meeting.start.timeIntervalSince(now) / 60, color = stage.color ?? ink
        // How far through the 20 minutes, 0 to 1.
        let progress = CGFloat(min(max((20 - left) / 20, 0), 1))
        switch self {
        case .bone: return fillingBone(progress, color)
        case .paws: return pawPrints(left > 13 ? 3 : left > 6 ? 2 : 1, color)
        case .ball: return rollingBall(progress, color)
        case .rotate: return [Countdown.bone, .paws, .ball][meeting.ordinal % 3].image(for: meeting, ink: ink, now: now)
        }
    }
}

/// SF Symbols has no bone, so it is drawn: a shaft with two knobs at each end, as separate shapes so overlaps
/// never cancel out. `inset` shrinks every part, giving the inner edge of an outline.
func boneParts(_ rect: NSRect, inset d: CGFloat) -> [NSBezierPath] {
    let h = rect.height, r = h * 0.27, shaft = h * 0.2
    var paths = [NSBezierPath(rect: NSRect(x: r, y: h / 2 - shaft + d, width: rect.width - 2 * r, height: 2 * (shaft - d)))]
    for x in [r, rect.width - r] {
        for y in [h / 2 - r * 0.85, h / 2 + r * 0.85] {
            paths.append(NSBezierPath(ovalIn: NSRect(x: x - r + d, y: y - r + d, width: 2 * (r - d), height: 2 * (r - d))))
        }
    }
    return paths
}

/// Punches the drawing out of what is already there, for outlines and seams without stroking overlapping shapes.
func knockout(_ draw: () -> Void) {
    NSGraphicsContext.current?.compositingOperation = .destinationOut
    draw()
    NSGraphicsContext.current?.compositingOperation = .sourceOver
}

/// An outline bone filling up from the left like a progress bar.
func fillingBone(_ progress: CGFloat, _ color: NSColor) -> NSImage {
    NSImage(size: NSSize(width: 16, height: 9), flipped: false) { rect in
        color.setFill()
        boneParts(rect, inset: 0).forEach { $0.fill() }
        knockout { boneParts(rect, inset: 0.9).forEach { $0.fill() } }
        NSRect(x: 0, y: 0, width: rect.width * progress, height: rect.height).clip()
        boneParts(rect, inset: 0).forEach { $0.fill() }
        return true
    }
}

/// Paw prints walking up to the dog, three, two, one, nearest the dog staying longest.
func pawPrints(_ count: Int, _ color: NSColor) -> NSImage? {
    guard let paw = NSImage(systemSymbolName: "pawprint.fill", accessibilityDescription: nil)?
        .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 7, weight: .regular).applying(.init(paletteColors: [color])))
    else { return nil }
    return NSImage(size: NSSize(width: 16 + paw.size.width, height: 12), flipped: false) { _ in
        for slot in (3 - count)..<3 {
            paw.draw(in: NSRect(x: CGFloat(slot) * 8, y: slot % 2 == 0 ? 0 : 4, width: paw.size.width, height: paw.size.height))
        }
        return true
    }
}

/// A ball rolling up to the dog's paws, its seam turning as it goes.
func rollingBall(_ progress: CGFloat, _ color: NSColor) -> NSImage {
    NSImage(size: NSSize(width: 26, height: 9), flipped: false) { rect in
        let r: CGFloat = 3.6, x = r + (rect.width - 2 * r) * progress, y = r + 0.5
        color.setFill()
        NSBezierPath(ovalIn: NSRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)).fill()
        knockout {
            let turn = NSAffineTransform()
            turn.translateX(by: x, yBy: y)
            turn.rotate(byDegrees: -progress * 720)
            let seam = NSBezierPath()
            seam.lineWidth = 0.9
            seam.appendArc(withCenter: NSPoint(x: -r * 1.25, y: 0), radius: r * 0.95, startAngle: -50, endAngle: 50)
            seam.transform(using: turn as AffineTransform)
            seam.stroke()
        }
        return true
    }
}

/// The countdown leads the dog, at its feet.
func withCountdown(_ dog: NSImage, _ indicator: NSImage) -> NSImage {
    let gap: CGFloat = 2, size = NSSize(width: indicator.size.width + gap + dog.size.width, height: dog.size.height)
    return NSImage(size: size, flipped: false) { _ in
        indicator.draw(in: NSRect(x: 0, y: 1, width: indicator.size.width, height: indicator.size.height))
        dog.draw(in: NSRect(x: indicator.size.width + gap, y: 0, width: dog.size.width, height: dog.size.height))
        return true
    }
}

// MARK: - App

/// Asks Shoji to quit and take the dog with it, so Shoji's busy check can still say no, and a "no" keeps both.
/// Without a running Shoji, the dog just quits.
@MainActor
func quitAll() {
    // Inside Shoji.app at Contents/Library/LoginItems/Dogbar.app.
    let shojiURL = Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
    guard let id = Bundle(url: shojiURL)?.bundleIdentifier,
          let shoji = NSRunningApplication.runningApplications(withBundleIdentifier: id).first
    else { return NSApp.terminate(nil) }
    // Brought forward so a "Quit Shoji?" question shows where you are.
    NSApp.yieldActivation(to: shoji)
    shoji.activate()
    DistributedNotificationCenter.default().postNotificationName(.init("fi.yan.shoji.quitAll"), object: id, deliverImmediately: true)
}

@MainActor
final class DogBar: NSObject, NSApplicationDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let store = Store()
    private lazy var host = Host(rootView: AnyView(PanelView(s: store)))
    private lazy var panel = makePanel()
    private var monitors: [Any] = []
    private var timer: Timer?
    private var minuteTimer: Timer?
    private var hotKey: EventHotKeyRef?
    private var openedByHotKey = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem.button?.target = self
        statusItem.button?.action = #selector(dogClicked)
        // Open on mouse-down, as a real menu does.
        statusItem.button?.sendAction(on: [.leftMouseDown, .rightMouseDown])
        store.onChange = { [weak self] in self?.render() }
        store.dismiss = { [weak self] in self?.close() }
        render()
        store.fetch()
        registerHotKey()
        // Prompts only the first time; afterwards it returns the stored answer.
        // EventKit answers on its own queue: not main-actor isolated, or Swift 6 traps.
        calendarStore.requestFullAccessToEvents { @Sendable [weak self] _, _ in
            DispatchQueue.main.async { self?.store.refreshMeeting() }
        }
        NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: calendarStore, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.store.refreshMeeting() }
        }
        // The countdown moves by the minute, so tick on the minute boundary rather than at an arbitrary offset.
        DispatchQueue.main.asyncAfter(deadline: .now() + 60 - Date().timeIntervalSince1970.truncatingRemainder(dividingBy: 60)) { [weak self] in
            self?.store.refreshMeeting()
            self?.minuteTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.store.refreshMeeting() }
            }
            self?.minuteTimer?.tolerance = 1
        }

        timer = Timer.scheduledTimer(withTimeInterval: refreshInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.store.fetch() }
        }
        timer?.tolerance = 30
        // Timers do not fire while the machine is asleep, so catch up on wake.
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.store.fetch()
                self?.store.refreshMeeting()
            }
        }
        center.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        }
    }

    private func render() {
        let counts = store.counts
        guard let button = statusItem.button else { return }
        button.imagePosition = .imageOnly

        // The recoloured artwork is not a template, so the body colour has to track the menu bar itself.
        let dark = button.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        let body: NSColor = dark ? .white : .black
        var image: NSImage?
        if store.error != nil {
            image = NSImage(systemSymbolName: "exclamationmark.circle", accessibilityDescription: "dogbar error")?
                .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: iconSize, weight: .semibold, scale: .medium)
                    .applying(NSImage.SymbolConfiguration(paletteColors: [body])))
        } else {
            let collar = counts[0] > 0 ? collarMine : counts[1] > 0 ? collarTeam : body
            image = dogImage(body: body, collar: collar)
        }
        // The calendar has nothing to do with GitHub, so the countdown shows even beside the error icon.
        if let dog = image, let meeting = store.meeting, let indicator = store.countdown.image(for: meeting, ink: body) {
            image = withCountdown(dog, indicator)
        }
        button.image = image

        button.alphaValue = iconOpacity
        let meetingLine = store.meeting.map { "\($0.title) \(untilText($0.start) == "now" ? "now" : "in " + untilText($0.start))" }
        button.toolTip = (store.error ?? zip(queries, counts).map { "\($0.0): \($1)" }.joined(separator: "\n"))
            + (meetingLine.map { "\n" + $0 } ?? "")
    }

    // MARK: Panel

    private func makePanel() -> NSPanel {
        let panel = KeyPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false   // the shade is feathered, so a window shadow would only outline it
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        // Control Center draws dark whatever the system appearance, so its labels are always white.
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.contentView = host
        host.onResize = { [weak self] in if self?.panel.isVisible == true { self?.place() } }
        return panel
    }

    /// Carbon hot keys are the one global-shortcut API that needs no Accessibility or Input Monitoring
    /// permission, and they work from a bare binary.
    private func registerHotKey() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, context in
            guard let context else { return noErr }
            Unmanaged<DogBar>.fromOpaque(context).takeUnretainedValue().toggle(byHotKey: true)
            return noErr
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), nil)
        RegisterEventHotKey(hotKeyCode, hotKeyModifiers, EventHotKeyID(signature: OSType(0x646F6762), id: 1),
                            GetApplicationEventTarget(), 0, &hotKey)
    }

    @objc private func dogClicked() { toggle(byHotKey: false) }

    func toggle(byHotKey: Bool) {
        if panel.isVisible { close(); return }
        openedByHotKey = byHotKey
        store.ignored = loadIgnored()
        store.worktrees = listWorktrees()
        store.refreshBranches()
        store.chromeProfiles = loadChromeProfiles()
        store.refreshMeeting()
        store.choosingProfile = false
        store.showActions = false
        store.showKeys = false
        // Both halves of the worktree module start folded each time.
        store.showWorktrees = false
        store.showMemo = false
        store.memo = loadMemo()
        store.cursor = nil
        if Date().timeIntervalSince(store.lastFetch ?? .distantPast) > menuOpenMinAge { store.fetch() }
        place()
        panel.makeKeyAndOrderFront(nil)
        statusItem.button?.highlight(true)

        // Our own clicks never reach a global monitor, so this fires only for clicks outside dogbar.
        if let m = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown], handler: { [weak self] _ in self?.close() }) {
            monitors.append(m)
        }
        if let m = NSEvent.addLocalMonitorForEvents(matching: .keyDown, handler: { [weak self] event in
            guard let self, self.handleKey(event) else { return event }
            return nil
        }) {
            monitors.append(m)
        }
    }

    /// Keys while the panel is open. It is the key window, so these arrive without any permission.
    private func handleKey(_ event: NSEvent) -> Bool {
        let key = event.charactersIgnoringModifiers?.lowercased() ?? ""
        // While the memo is being written every key is text and only Esc leaves. With no main menu, nothing maps
        // ⌘X ⌘C ⌘V ⌘A ⌘Z to the text view, so they are passed on by hand.
        if store.editingMemo {
            if event.keyCode == 53 { withAnimation(.snappy(duration: 0.2)) { store.editingMemo = false }; return true }
            guard event.modifierFlags.contains(.command) else { return false }
            let action: String? = switch key {
            case "x": "cut:"
            case "c": "copy:"
            case "v": "paste:"
            case "a": "selectAll:"
            case "z": event.modifierFlags.contains(.shift) ? "redo:" : "undo:"
            default: nil
            }
            guard let action else { return false }
            return NSApp.sendAction(Selector(action), to: nil, from: nil)
        }
        // "C" mode takes the next key: a digit picks a profile, anything else just leaves the mode.
        if store.choosingProfile {
            if let number = Int(key), number > 0 { store.launchProfile(number) }
            withAnimation(.snappy(duration: 0.2)) { store.choosingProfile = false }
            return true
        }
        if event.modifierFlags.contains(.command) {
            guard key == "c" else { return false }
            store.copyCursorLink()
            return true
        }
        switch event.keyCode {
        case 53: close()                      // Esc
        case 125: store.move(1)               // ↓
        case 126: store.move(-1)              // ↑
        case 36, 76:                          // Return, Enter
            if store.showMemo && store.cursor == nil { withAnimation(.snappy(duration: 0.2)) { store.editingMemo = true } }
            else { store.openCursor() }
        default:
            switch key {
            case "1", "2", "3": store.toggle(Int(key)! - 1)
            case "w": withAnimation(.snappy(duration: 0.2)) { store.showWorktrees.toggle() }
            case "c" where Browser.chrome.installed: withAnimation(.snappy(duration: 0.2)) { store.choosingProfile = true }
            case "k": withAnimation(.snappy(duration: 0.2)) { store.showKeys.toggle() }
            case "r": store.fetch()
            case "f": store.newFinderWindow()
            case "m": withAnimation(.snappy(duration: 0.2)) { store.showMemo.toggle() }
            default: return false
            }
        }
        return true
    }

    private func close() {
        panel.orderOut(nil)
        statusItem.button?.highlight(false)
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
    }

    /// Hangs the panel under the dog with its top edge fixed, so it grows downwards as content changes.
    /// From the shortcut on another display, it drops in at that display's top right instead, as Control
    /// Center does, so it appears where you are even in a full-screen Space with the menu bar hidden.
    private func place() {
        guard let button = statusItem.button, let window = button.window, let dogScreen = window.screen ?? NSScreen.main else { return }
        let size = host.fittingSize
        let mouse = NSEvent.mouseLocation
        let here = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? dogScreen
        let frame: NSRect
        if openedByHotKey && here != dogScreen {
            let visible = here.visibleFrame
            frame = NSRect(x: visible.maxX - size.width - 8, y: visible.maxY - size.height - 6, width: size.width, height: size.height)
        } else {
            let anchor = window.convertToScreen(button.convert(button.bounds, to: nil))
            let visible = dogScreen.visibleFrame
            let x = min(max(anchor.minX, visible.minX + 8), visible.maxX - size.width - 8)
            // A hidden menu bar (full-screen Space) can leave the dog above the visible area; stay on screen.
            let top = min(anchor.minY, visible.maxY) - 6
            frame = NSRect(x: x, y: top - size.height, width: size.width, height: size.height)
        }
        panel.setFrame(frame, display: true)
        panel.invalidateShadow()
    }
}

/// Borderless panels refuse key status by default, and without it Esc never arrives.
final class KeyPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

/// Reports SwiftUI size changes (a refresh, the worktree list expanding) so the panel can be re-hung.
final class Host: NSHostingView<AnyView> {
    var onResize: () -> Void = {}
    override func invalidateIntrinsicContentSize() {
        super.invalidateIntrinsicContentSize()
        DispatchQueue.main.async { [weak self] in self?.onResize() }
    }
}

// --once: same code path, printed to stdout, for checking config and token from a terminal.
if CommandLine.arguments.contains("--once") {
    let done = DispatchGroup()
    nonisolated(unsafe) var status: Int32 = 0  // the fetches only ever set it to 1; read after done.wait()
    nonisolated(unsafe) var linearLine: String?
    let ignored = loadIgnored()

    done.enter()
    fetchLinear { result, error in
        if let error { linearLine = "Linear inbox: error — \(error)"; status = 1 }
        else if let result {
            linearLine = "Linear inbox: \(result.unread) unread"
                + (result.snoozed > 0 ? ", \(result.snoozed) snoozed" : "")
                + "\nAssigned: \(result.started) in progress, \(result.todo) todo, \(result.backlog) backlog"
        } else { linearLine = "Linear inbox: no token configured" }
        done.leave()
    }

    done.enter()
    fetchPRs { groups, error in
        if let error { FileHandle.standardError.write(Data("error: \(error)\n".utf8)); status = 1 }
        if let groups {
            for (query, prs) in zip(queries, groups) {
                let shown = prs.filter { !ignored.contains($0.slug) }
                print("\(query.0): \(shown.count)\(prs.count > shown.count ? " (\(prs.count - shown.count) ignored)" : "")")
                shown.forEach { pr in
                    let mark = query.0 == "Own" ? pr.approvalMark.map { " \($0)" } ?? "" : ""
                    print("  [\(pr.chipText)\(mark)]  \(pr.slug)  \(pr.title)")
                }
            }
        }
        done.leave()
    }

    done.wait()
    if let linearLine { print(linearLine) }
    // From a terminal, macOS checks the terminal's calendar access, not dogbar's.
    if EKEventStore.authorizationStatus(for: .event) != .fullAccess {
        print("Calendar: no access for this process")
    } else if let meeting = nextMeeting() {
        print("Next meeting: \(meeting.title) \(untilText(meeting.start) == "now" ? "now" : "in " + untilText(meeting.start)) (\(meeting.start.formatted(date: .omitted, time: .shortened)))")
    } else {
        print("Next meeting: none in the next 24 h")
    }
    let worktrees = listWorktrees()
    print("Worktrees: \(worktrees.count) (links in \(Browser.current.name), worktrees in \(Editor.current.name))")
    worktrees.forEach { print("  [\($0.chipText ?? "-")]  \($0.title)") }
    watchedClones.forEach { path in
        let sync = syncText(aheadBehind(path)).map { " " + $0 } ?? ""
        print("Branch: \((path as NSString).abbreviatingWithTildeInPath) \(checkedOutBranch(path) ?? "not a clone")\(sync)")
    }
    exit(status)
}

// Login (the LaunchAgent) and Shoji can both start the dog; only the first one stays.
if let id = Bundle.main.bundleIdentifier,
   NSRunningApplication.runningApplications(withBundleIdentifier: id).contains(where: { $0 != .current }) {
    exit(0)
}

let app = NSApplication.shared
let delegate = DogBar()
app.delegate = delegate
// .accessory keeps it out of the Dock, so no app bundle is needed.
app.setActivationPolicy(.accessory)
app.run()
