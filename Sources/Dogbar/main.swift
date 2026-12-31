import Carbon
import Cocoa
import EventKit
import SwiftUI

let linearPageSize = 250
let refreshInterval: TimeInterval = 300
let menuOpenMinAge: TimeInterval = 30
let perQueryLimit = 30
let iconSize: CGFloat = 20
/// ⌃⌥D, "D for dog"; ⌃⌥T translates the clipboard; ⌃⌥L asks Hachi, as ⌘L does in Shoji; ⌃⌥P shows the reviews and ⌃⌥M the memo.
let hotKeyCodes = [kVK_ANSI_D, kVK_ANSI_T, kVK_ANSI_L, kVK_ANSI_P, kVK_ANSI_M].map(UInt32.init), hotKeyModifiers = UInt32(controlKey | optionKey)
let collarTeam = NSColor(red: 0.20, green: 0.80, blue: 0.25, alpha: 1)
let collarMine = NSColor(red: 1.00, green: 0.70, blue: 0.05, alpha: 1)
let iconOpacity: CGFloat = 1.0

struct PR {
    let repo: String, number: Int, title: String, url: String, reviewDecision: String?
    var additions: Int?, deletions: Int?
    var slug: String { "\(repo)#\(number)" }
    var shortName: String { String(repo.split(separator: "/").last ?? "") }
    var shortTitle: String { title.count > 80 ? String(title.prefix(79)) + "…" : title }
    var chipText: String {
        shortName.lowercased() == primaryRepo ? "\(number)" : "\(shortName) \(number)"
    }
    /// "+123 −12", the lines it changes; nil while GitHub has counted none.
    var sizeText: String? {
        guard let additions, let deletions, additions + deletions > 0 else { return nil }
        return "+\(additions) −\(deletions)"
    }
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

/// `dogasset.swift` decoded once into RGBA8, to walk byte by byte.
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

    // Cropped to the drawing, or the dog fills only ~70% of the icon height.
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

/// The outline becomes `body`, its darkness as opacity, which drops the source's pale halo. The collar is the only
/// saturated region, so one image serves every state; it can't be a template, having two colours.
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

    let size = NSSize(width: iconSize * CGFloat(w) / CGFloat(h), height: iconSize)
    let image = NSImage(size: size)
    image.addRepresentation(out)
    image.size = size
    // A shear rather than a rotation, which would shrink the dog to fit the menu bar.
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

/// Read with `/usr/bin/security`, which made the items, so the default ACL allows it without a prompt.
func keychainToken(_ account: String) -> String? {
    shell("/usr/bin/security", ["find-generic-password", "-s", "dogbar", "-a", account, "-w"])
}

func githubToken() -> String? { keychainToken("github") }

func linearToken() -> String? { keychainToken("linear") }

// MARK: - GitHub

func graphQLString(_ s: String) -> String {
    "\"" + s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
}

/// `sizes` asks for the lines each PR changes too.
func fetchPRs(sizes: Bool = true, _ completion: @escaping @Sendable ([[PR]]?, String?) -> Void) {
    // No token is "not connected", not an error.
    guard let token = githubToken() else { return completion(nil, nil) }

    let queries = queries, team = team, slug = team.split(separator: "/").map(String.init)
    let members = slug.count == 2
        ? "members: organization(login: \(graphQLString(slug[0]))) { team(slug: \(graphQLString(slug[1]))) { members(first: 100) { nodes { login } } } }" : ""
    let involved = """
        viewer { login } \(members)
        involved: search(type: ISSUE, query: \(graphQLString(involvedQuery)), first: 100) {
          nodes { ... on PullRequest { number title url reviewDecision \(sizes ? "additions deletions" : "") repository { nameWithOwner } viewerLatestReview { state }
            latestOpinionatedReviews(first: 20) { nodes { state author { login } onBehalfOf(first: 5) { nodes { combinedSlug } } } }
            timelineItems(last: 50, itemTypes: [REVIEW_REQUESTED_EVENT, REVIEW_REQUEST_REMOVED_EVENT]) { nodes { __typename
              ... on ReviewRequestedEvent { requestedReviewer { ... on User { login } ... on Team { combinedSlug } } }
              ... on ReviewRequestRemovedEvent { requestedReviewer { ... on User { login } ... on Team { combinedSlug } } }
            } }
          } }
        }

        """
    // No team, no Team query.
    let body = "query {" + involved + queries.enumerated().filter { !$0.element.1.isEmpty }.map {
        """
        q\($0.offset): search(type: ISSUE, query: \(graphQLString($0.element.1)), first: \(perQueryLimit)) {
          nodes { ... on PullRequest { number title url reviewDecision \(sizes ? "additions deletions" : "") repository { nameWithOwner } } }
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
        let all = json["errors"] as? [[String: Any]] ?? []
        // A size GitHub can't tell takes its whole PR out of the answer, so the queue is asked for again without sizes.
        if sizes, all.contains(where: { ["additions", "deletions"].contains(($0["path"] as? [Any])?.last as? String) }) {
            return fetchPRs(sizes: false, completion)
        }
        // Without the members or the reviewed PRs the open requests still count, so those errors don't fail the fetch.
        let errors = all.filter { !["members", "involved"].contains(($0["path"] as? [Any])?.first as? String) }
        if let message = errors.first?["message"] as? String { return completion(nil, message) }
        guard let payload = json["data"] as? [String: Any] else { return completion(nil, "No data in response") }

        var groups = (0..<queries.count).map { nodes(payload["q\($0)"]).compactMap(pullRequest) }
        let asked = nodes(payload["involved"])
        let queue = ReviewQueue(you: (payload["viewer"] as? [String: Any])?["login"] as? String ?? "", team: team,
                                members: nodes(((payload["members"] as? [String: Any])?["team"] as? [String: Any])?["members"]).compactMap { $0["login"] as? String })
        let slugs = queue.groups(me: groups[0].map(\.slug), team: groups[1].map(\.slug), involved: asked.compactMap(involvement))
        let bySlug = Dictionary((groups[0] + groups[1] + asked.compactMap(pullRequest)).map { ($0.slug, $0) }, uniquingKeysWith: { first, _ in first })
        groups[0] = slugs.me.compactMap { bySlug[$0] }
        groups[1] = slugs.team.compactMap { bySlug[$0] }
        completion(groups, nil)
    }.resume()
}

private func nodes(_ connection: Any?) -> [[String: Any]] {
    // One it can't show comes as null.
    ((connection as? [String: Any])?["nodes"] as? [Any] ?? []).compactMap { $0 as? [String: Any] }
}

private func pullRequest(_ node: [String: Any]) -> PR? {
    guard let number = node["number"] as? Int, let title = node["title"] as? String, let url = node["url"] as? String,
          let repo = (node["repository"] as? [String: Any])?["nameWithOwner"] as? String
    else { return nil }
    return PR(repo: repo, number: number, title: title, url: url, reviewDecision: node["reviewDecision"] as? String,
              additions: node["additions"] as? Int, deletions: node["deletions"] as? Int)
}

private func involvement(_ node: [String: Any]) -> Involvement? {
    guard let pr = pullRequest(node) else { return nil }
    return Involvement(
        slug: pr.slug,
        requests: nodes(node["timelineItems"]).compactMap { event in
            let reviewer = event["requestedReviewer"] as? [String: Any]
            guard let name = (reviewer?["login"] ?? reviewer?["combinedSlug"]) as? String else { return nil }
            return (name, event["__typename"] as? String == "ReviewRequestRemovedEvent")
        },
        approvals: nodes(node["latestOpinionatedReviews"]).compactMap { review in
            guard review["state"] as? String == "APPROVED", let author = (review["author"] as? [String: Any])?["login"] as? String else { return nil }
            return (author, nodes(review["onBehalfOf"]).compactMap { $0["combinedSlug"] as? String })
        },
        youReviewed: node["viewerLatestReview"] is [String: Any]
    )
}

// MARK: - Worktrees

struct Worktree {
    let repo: String, branch: String, path: String

    /// Linear branch names lead with the issue key (`eng-1234-…`), whose number becomes the chip.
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

/// A worktree holds a `.git` file; a branch with a slash nests a level deeper.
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
    // A `.git` file's birth time is when its worktree was made.
    let created = { (tree: Worktree) in
        (try? fm.attributesOfItem(atPath: "\(tree.path)/.git"))?[.creationDate] as? Date ?? .distantPast
    }
    return trees.sorted { created($0) > created($1) }
}

/// From `HEAD`, no git process: a short hash when detached, nil when not a clone.
func checkedOutBranch(_ path: String) -> String? {
    var gitDir = path + "/.git"
    if let pointer = try? String(contentsOfFile: gitDir, encoding: .utf8), pointer.hasPrefix("gitdir: ") {
        gitDir = pointer.dropFirst(8).trimmingCharacters(in: .whitespacesAndNewlines)
    }
    guard let head = try? String(contentsOfFile: gitDir + "/HEAD", encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)
    else { return nil }
    return head.hasPrefix("ref: refs/heads/") ? String(head.dropFirst(16)) : String(head.prefix(7))
}

/// Unlike the branch, this needs git itself, so it runs off the main thread.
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
    /// `-n` opens a new window; a bare `zed <dir>` follows Zed's `cli_default_open_behavior`.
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

    /// An uninstalled choice falls back to the system default.
    func open(_ url: URL) {
        guard let app = appURL else { NSWorkspace.shared.open(url); return }
        NSWorkspace.shared.open([url], withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration())
    }
}

// MARK: - Memo

/// Shared with Shoji's scratchpad.
func loadMemo() -> String { (try? String(contentsOf: SharedFiles.memo, encoding: .utf8)) ?? "" }

func saveMemo(_ text: String) {
    try? text.write(to: SharedFiles.memo, atomically: true, encoding: .utf8)
}

// MARK: - Chrome profiles

/// macOS guards Chrome's data from other apps, so `sync-chrome-profiles`, run once from a terminal, copies the
/// profile names here as `<directory>\t<name>` lines.
let chromeProfilesPath = ("~/.config/dogbar/chrome-profiles" as NSString).expandingTildeInPath

struct ChromeProfile: Hashable {
    let directory: String, name: String

    /// Chrome hands `-n` to its running instance as a window in that profile.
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

// MARK: - Linear

struct LinearStatus {
    var unread = 0, snoozed = 0, started = 0, todo = 0, backlog = 0
}

/// Snoozed can't be filtered server side, so it's counted from the latest page: a floor. `IssueFilter` does filter,
/// so the issue counts are exact.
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

/// Every calendar in Calendar.app, Google ones included. Access is tied to the code signature.
nonisolated(unsafe) let calendarStore = EKEventStore()
let meetingLookahead: TimeInterval = 24 * 3600
/// A meeting stays next this long after it starts, in case you're late.
let meetingGrace: TimeInterval = 5 * 60

struct Meeting {
    let title: String, start: Date
    /// Its place among the day's meetings, which picks its countdown design.
    var ordinal = 0
}

func nextMeeting(after now: Date = Date()) -> Meeting? {
    guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else { return nil }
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

/// Rounded up below an hour, so a meeting never seems sooner than it is.
func untilText(_ date: Date, from now: Date = Date()) -> String {
    let minutes = Int((date.timeIntervalSince(now) / 60).rounded(.up))
    if minutes <= 0 { return "now" }
    if minutes < 60 { return "\(minutes) min" }
    if minutes >= 300 { return "\(minutes / 60) h" }
    return "\(minutes / 60) h" + (minutes % 60 > 0 ? " \(minutes % 60) min" : "")
}

/// From 20 minutes out: the menu bar's ink, green from 10, amber from 2 through the grace minutes.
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

/// Rotate goes by the meeting's place in the day, so a meeting keeps one design throughout.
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
        let progress = CGFloat(min(max((20 - left) / 20, 0), 1))
        switch self {
        case .bone: return fillingBone(progress, color)
        case .paws: return pawPrints(left > 13 ? 3 : left > 6 ? 2 : 1, color)
        case .ball: return rollingBall(progress, color)
        case .rotate: return [Countdown.bone, .paws, .ball][meeting.ordinal % 3].image(for: meeting, ink: ink, now: now)
        }
    }
}

/// SF Symbols has no bone. Separate shapes, so overlaps never cancel out; `inset` gives an outline's inner edge.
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

/// Punched out rather than stroked, so overlapping shapes leave no seams.
func knockout(_ draw: () -> Void) {
    NSGraphicsContext.current?.compositingOperation = .destinationOut
    draw()
    NSGraphicsContext.current?.compositingOperation = .sourceOver
}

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

func withCountdown(_ dog: NSImage, _ indicator: NSImage) -> NSImage {
    let gap: CGFloat = 2, size = NSSize(width: indicator.size.width + gap + dog.size.width, height: dog.size.height)
    return NSImage(size: size, flipped: false) { _ in
        indicator.draw(in: NSRect(x: 0, y: 1, width: indicator.size.width, height: indicator.size.height))
        dog.draw(in: NSRect(x: indicator.size.width + gap, y: 0, width: dog.size.width, height: dog.size.height))
        return true
    }
}

// MARK: - App

/// The dog lives inside Shoji.app at Contents/Library/LoginItems/Dogbar.app, so a Debug dog finds the Debug Shoji.
let shojiURL = Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent()
let shojiID = Bundle(url: shojiURL)?.bundleIdentifier
/// Hachi's head from Shoji's asset catalog, the mark of a thread that needs you; Shoji's icon outside Shoji.app.
let shojiMark = Bundle(url: shojiURL)?.image(forResource: "HachiPortrait") ?? NSWorkspace.shared.icon(forFile: shojiURL.path(percentEncoded: false))

/// Shoji quits first, so its busy check can still say no; only a quit that goes through takes the dog.
@MainActor
func quitAll() {
    guard let id = shojiID,
          let shoji = NSRunningApplication.runningApplications(withBundleIdentifier: id).first
    else { return NSApp.terminate(nil) }
    // So a "Quit Shoji?" question shows where you are.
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
    private var hotKeys = [EventHotKeyRef?](repeating: nil, count: hotKeyCodes.count)
    private var openedByHotKey = false
    /// While the island is chosen and a display has a notch.
    private var noren: Noren?
    /// A command was left running in the island for another app or Space.
    private var askLeft = false
    /// Asked from the island with Shoji's command, its recent questions too.
    private lazy var hachi = AskHachi(refocus: { [weak self] in if self?.store.stage == .ask { self?.close() } },
                                      environment: ProcessInfo.processInfo.environment.forCommands,
                                      defaults: isDemo ? nil : shojiID.flatMap(UserDefaults.init(suiteName:)))
    private lazy var settings = SettingsModel()
    private var settingsWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem.button?.target = self
        statusItem.button?.action = #selector(dogClicked)
        // Open on mouse-down, as a real menu does.
        statusItem.button?.sendAction(on: [.leftMouseDown, .rightMouseDown])
        store.onChange = { [weak self] in self?.render() }
        store.dismiss = { [weak self] in self?.shut() }
        store.openSettings = { [weak self] in self?.showSettings($0) }
        store.formChanged = { [weak self] in self?.syncIsland() }
        store.leftAsk = { [weak self] in self?.hachi.close() }
        store.summon = { [weak self] in if $0 == .ask { self?.askHachi() } else { self?.unfold($0) } }
        store.away = { [weak self] in self?.away() }
        settings.onApply = { [weak self] in self?.applySettings() }
        NSApp.mainMenu = editMenu()
        // From Shoji's ⌘,. A dog Shoji had to start gets `--settings` instead.
        DistributedNotificationCenter.default().addObserver(forName: .init("dev.dogbar.openSettings"), object: Bundle.main.bundleIdentifier, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.showSettings(.shoji) }
        }
        // Shoji's ⌘L. Only an island that shows answers, so Shoji opens its own field when nothing comes back.
        DistributedNotificationCenter.default().addObserver(forName: DogForm.ask, object: Bundle.main.bundleIdentifier, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.noren != nil, !isDemo else { return }
                DistributedNotificationCenter.default().postNotificationName(DogForm.askTaken, object: shojiID, deliverImmediately: true)
                self.askHachi()
            }
        }
        if CommandLine.arguments.contains("--settings") { DispatchQueue.main.async { self.showSettings(.shoji) } }
        render()
        store.fetch()
        registerHotKey()
        syncIsland()
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.syncIsland() }
        }
        // macOS asks once. EventKit answers off the main thread, so the closure can't be main-actor isolated.
        if !isDemo {
            calendarStore.requestFullAccessToEvents { @Sendable [weak self] _, _ in
                DispatchQueue.main.async { self?.store.refreshMeeting() }
            }
        }
        NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: calendarStore, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.store.refreshMeeting() }
        }
        // On the minute boundary, as the countdown moves by the minute.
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
            MainActor.assumeIsolated { self?.away() }
        }
        #if DEBUG
        if isDemo {
            toggle(byHotKey: demoStage != nil)
            store.showDemo()
            switch demoStage {
            case .ask: askHachi()
            case .ears: close()
            case let stage?: store.stage = stage
            case nil: break
            }
            if CommandLine.arguments.contains("--fold") { DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { self.close() } }
        }
        #endif
    }

    private func render() {
        if settingsWindow?.isVisible == true, settings.fetchErrors.github != store.error || settings.fetchErrors.linear != store.linearError {
            settings.fetchErrors = (store.error, store.linearError)
        }
        guard let button = statusItem.button else { return }
        button.imagePosition = .imageOnly

        // Not a template, so the body colour follows the menu bar's appearance.
        let dark = button.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        let body: NSColor = dark ? .white : .black
        var image: NSImage?
        if store.error != nil {
            image = NSImage(systemSymbolName: "exclamationmark.circle", accessibilityDescription: "dogbar error")?
                .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: iconSize, weight: .semibold, scale: .medium)
                    .applying(NSImage.SymbolConfiguration(paletteColors: [body])))
        } else {
            image = dogImage(body: body, collar: store.collar ?? body)
        }
        // The calendar doesn't depend on GitHub, so the countdown shows beside the error icon too.
        if Part.calendar.isOn, let dog = image, let meeting = store.meeting, let indicator = store.countdown.image(for: meeting, ink: body) {
            image = withCountdown(dog, indicator)
        }
        button.image = image
        #if DEBUG
        if isDemo, let path = ProcessInfo.processInfo.environment["DOGBAR_DEMO_ICON"], let image,
           let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(image.size.width * 4), pixelsHigh: Int(image.size.height * 4),
                                      bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) {
            rep.size = image.size
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
            image.draw(in: NSRect(origin: .zero, size: image.size))
            NSGraphicsContext.restoreGraphicsState()
            try? rep.representation(using: .png, properties: [:])?.write(to: URL(filePath: path))
        }
        #endif

        button.alphaValue = iconOpacity
        let meetingLine = store.meeting.map { "\($0.title) \(untilText($0.start) == "now" ? "now" : "in " + untilText($0.start))" }
        button.toolTip = (store.error ?? zip(queries, store.counts).map { "\($0.0): \($1)" }.joined(separator: "\n"))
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

    /// Carbon hot keys need no Accessibility or Input Monitoring permission.
    private func registerHotKey() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let context else { return noErr }
            var key = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                              MemoryLayout<EventHotKeyID>.size, nil, &key)
            let dog = Unmanaged<DogBar>.fromOpaque(context).takeUnretainedValue()
            switch key.id {
            case 2: dog.translate()
            case 3: dog.askHachi()
            case 4: dog.showReviews()
            case 5: dog.writeMemo()
            default: dog.toggle(byHotKey: true)
            }
            return noErr
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), nil)
        for index in 0..<2 { setHotKey(index, on: true) }
        syncPartKeys()
    }

    /// A part switched off leaves its key to other apps.
    private func syncPartKeys() {
        setHotKey(3, on: Part.github.isOn)
        setHotKey(4, on: Part.memo.isOn)
    }

    private func setHotKey(_ index: Int, on: Bool) {
        // A demo is for pictures: the keys stay the installed dog's.
        if isDemo { return }
        if on, hotKeys[index] == nil {
            RegisterEventHotKey(hotKeyCodes[index], hotKeyModifiers, EventHotKeyID(signature: OSType(0x646F6762), id: UInt32(index + 1)),
                                GetApplicationEventTarget(), 0, &hotKeys[index])
        } else if !on, let key = hotKeys[index] {
            UnregisterEventHotKey(key)
            hotKeys[index] = nil
        }
    }

    // MARK: Island

    /// The island shows while it is chosen and a display has a notch. The menu bar dog stays for any display without one,
    /// and ⌃⌥L is only the dog's while there is an island to ask in.
    private func syncIsland() {
        // A demo shows the island only when asked for one, whatever the setting.
        let screen = (isDemo ? demoStage != nil : store.form == .island) ? NSScreen.screens.first { $0.notch != nil } : nil
        if let screen, let notch = screen.notch {
            if noren == nil {
                let noren = Noren(store: store, hachi: hachi)
                // However the keyboard left a running command (a click, ⌘Tab, another Space), and until it is back.
                NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: noren.panel, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { if self?.isAsking == true { self?.askLeft = true } }
                }
                NotificationCenter.default.addObserver(forName: NSWindow.didBecomeKeyNotification, object: noren.panel, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.askLeft = false }
                }
                self.noren = noren
            }
            noren?.show(on: screen, notch: notch)
        } else if let noren {
            if noren.isOpen { close() }
            noren.hide()
            self.noren = nil
        }
        statusItem.isVisible = noren == nil || store.dogInBar || NSScreen.screens.contains { $0.notch == nil }
        setHotKey(2, on: noren != nil)
    }

    /// From the shortcut, the island opens where the pointer is on its display, or where there is no menu bar dog to open under.
    /// A click on a dog kept in the menu bar opens it too, on that display.
    private var opensIsland: Bool {
        guard let noren, openedByHotKey || store.dogInBar else { return false }
        return !statusItem.isVisible || noren.screen.map { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) } == true
    }

    /// ⌃⌥L and the island's paw: again closes it.
    func askHachi() {
        guard let noren else { return NSSound.beep() }
        if store.stage == .ask {
            // Left for another app meanwhile, the shortcut returns to it, as ⌘L does in Shoji.
            if noren.panel.isKeyWindow && !askLeft || isDemo { return shut() }
            askLeft = false
            noren.open(.ask)
            return
        }
        hachi.open(command: isDemo ? "echo" : nil)
        unfold(.ask)
        // Its window is the island, which has the keyboard now.
        hachi.keyChanged(true)
    }

    /// Opens the island, or moves an open one to another stage.
    private func unfold(_ stage: NorenStage) {
        guard let noren else { return }
        if panel.isVisible { close() }
        if !noren.isOpen {
            reload()
            store.pickUsageDrawing()
            watch(noren.panel)
        }
        noren.open(stage)
        store.fetchUsage()
    }

    private var isOpen: Bool { panel.isVisible || noren?.isOpen == true }
    private var isAsking: Bool { store.stage == .ask && hachi.stage == .working }

    /// A click elsewhere or another Space closes what is open, but never stops a command, and the answer to one left
    /// running waits in the island, which is on every Space, until you are back at it. Whether it was left is the
    /// keyboard's to say (`askLeft`): a Space switch or a press on the island's margin may leave it where it is.
    private func away() {
        if isAsking || askLeft && store.stage == .ask { return }
        close()
    }

    /// Closing by the dog, its keys or a button: not while a command works, which only Esc stops.
    private func shut() {
        if isAsking { NSSound.beep() } else { close() }
    }

    /// A command still running would outlive the dog and its time limit.
    func applicationWillTerminate(_ notification: Notification) {
        if noren != nil { hachi.close() }
    }

    /// Again on an open translation closes it; on a panel open without one, adds it.
    func translate() {
        // Leaving the field would stop its command.
        if isAsking { return NSSound.beep() }
        if isOpen && store.translation != nil { close(); return }
        if !isOpen { toggle(byHotKey: true) }
        // An island left open for an answer gets the keyboard back with it.
        if let noren, noren.isOpen { noren.open(.translate) }
        store.translateClipboard()
    }

    /// ⌃⌥P: the whole list with its first PR picked, so Return opens it. Again closes.
    func showReviews() {
        // Settings can also change from a terminal, which tells nobody.
        guard Part.github.isOn else { return syncPartKeys() }
        if isAsking { return NSSound.beep() }
        let wasOpen = isOpen
        if !wasOpen { toggle(byHotKey: true) }
        let onList = noren?.isOpen != true || store.stage == .tray(.reviews)
        if wasOpen, onList, store.filter == [0, 1, 2], store.cursorPRs == 0 || store.cursor.map({ $0 < store.cursorPRs }) == true { return close() }
        if let noren, noren.isOpen { noren.open(.tray(.reviews)) }
        store.choosingProfile = false
        store.editingMemo = false
        store.filter = [0, 1, 2]
        store.pick.id = store.cursorPRs > 0 ? store.rows.first?.pr.slug : nil
    }

    /// ⌃⌥M: the memo, ready to type in. Again closes.
    func writeMemo() {
        guard Part.memo.isOn else { return syncPartKeys() }
        if isAsking { return NSSound.beep() }
        if isOpen && store.editingMemo { return close() }
        if !isOpen { toggle(byHotKey: true) }
        if let noren, noren.isOpen { noren.open(.tray(.memo)) }
        store.choosingProfile = false
        store.showMemo = true
        store.editingMemo = true
    }

    @objc private func dogClicked() { toggle(byHotKey: false) }

    func toggle(byHotKey: Bool) {
        if isOpen { shut(); return }
        openedByHotKey = byHotKey
        if opensIsland { return unfold(.tray(.home)) }
        reload()
        place()
        panel.makeKeyAndOrderFront(nil)
        statusItem.button?.highlight(true)
        watch(panel)
    }

    /// What an opening dropdown or island rereads, and the state it starts from.
    private func reload() {
        store.ignored = loadIgnored()
        store.worktrees = listWorktrees()
        store.refreshBranches()
        store.chromeProfiles = loadChromeProfiles()
        store.refreshMeeting()
        store.choosingProfile = false
        store.showActions = false
        store.showKeys = false
        store.showWorktrees = false
        store.showMemo = false
        store.memo = loadMemo()
        store.keyGroups = PersonalKeys.load()
        store.pick.id = nil
        store.translation = nil
        if Date().timeIntervalSince(store.lastFetch ?? .distantPast) > menuOpenMinAge { store.fetch() }
    }

    /// While the dropdown or the island is open: a click elsewhere closes it, and its keys are the dog's.
    private func watch(_ window: NSWindow) {
        // Our own clicks never reach a global monitor, so this fires only for clicks outside dogbar.
        if let m = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown], handler: { [weak self] _ in
            self?.away()
        }) {
            monitors.append(m)
        }
        if let m = NSEvent.addLocalMonitorForEvents(matching: .keyDown, handler: { [weak self] event in
            // Only its own keys: Settings may be open beside it, and typing there must stay text.
            guard let self, event.window === window, self.handleKey(event) else { return event }
            return nil
        }) {
            monitors.append(m)
        }
    }

    /// The island's own keys; nil leaves the key to the dropdown's rules, which its trays share.
    private func islandKey(_ event: NSEvent) -> Bool? {
        let key = event.charactersIgnoringModifiers ?? ""
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting(.capsLock)
        // Shoji's key reaches the dog while the island has the keyboard: it closes what it opened.
        if flags == .command, key.lowercased() == "l" {
            // The press that opened it from Shoji repeats into the island while held.
            if !event.isARepeat { askHachi() }
            return true
        }
        if store.stage == .ask {
            // While an input method composes, its keys (Esc cancels) are its own.
            if (noren?.panel.firstResponder as? NSTextInputClient)?.hasMarkedText() == true { return false }
            return hachi.key(key, plain: flags.isEmpty) || editingKey(event)
        }
        // Nothing else of the dog's shows beside a translation.
        if store.stage == .translate { return event.keyCode == 53 || flags.contains(.command) ? nil : true }
        guard case .tray(let tab) = store.stage, !store.editingMemo, !store.choosingProfile, !flags.contains(.command) else { return nil }
        switch (event.keyCode, key.lowercased()) {
        case (123, _), (124, _): store.stage = .tray(tab.next(event.keyCode == 124 ? 1 : -1, among: store.tabs))
        case (125, _) where tab == .home && store.tabs.contains(.reviews):
            store.stage = .tray(.reviews)
            store.move(1)
        case (_, "1"), (_, "2"), (_, "3"):
            if tab == .reviews { return nil }
            guard store.tabs.contains(.reviews) else { return true }
            store.filter = [Int(key)! - 1]
            store.stage = .tray(.reviews)
        // A tab switched off takes its key with it, rather than leaving it to the dropdown's sections.
        case (_, "w"), (_, "m"), (_, "k"), (_, "p"):
            let to: NorenTab = switch key.lowercased() {
            case "w": .worktrees
            case "m": .memo
            case "k": .keys
            default: .reviews
            }
            guard store.tabs.contains(to) else { break }
            // P is the whole list, whatever a Home tile narrowed it to.
            if to == .reviews && tab != .reviews { store.filter = [0, 1, 2] }
            store.stage = .tray(tab == to ? .home : to)
        case (_, "a"): askHachi()
        default: return nil
        }
        return true
    }

    /// Neither window activates the dog, so its menu can't be relied on for editing keys; they're passed to the text view here.
    private func editingKey(_ event: NSEvent) -> Bool {
        guard event.modifierFlags.contains(.command) else { return false }
        let action: String? = switch event.charactersIgnoringModifiers?.lowercased() {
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

    /// The panel is the key window, so its keys need no permission.
    private func handleKey(_ event: NSEvent) -> Bool {
        let key = event.charactersIgnoringModifiers?.lowercased() ?? ""
        if noren?.isOpen == true, let taken = islandKey(event) { return taken }
        // While the memo is edited, keys are text and only Esc leaves.
        if store.editingMemo {
            if event.keyCode == 53 { withAnimation(.snappy(duration: 0.2)) { store.editingMemo = false }; return true }
            return editingKey(event)
        }
        // "C" mode takes the next key: a digit picks a profile, anything else just leaves the mode.
        if store.choosingProfile {
            if let number = Int(key), number > 0 { store.launchProfile(number) }
            withAnimation(.snappy(duration: 0.2)) { store.choosingProfile = false }
            return true
        }
        if event.modifierFlags.contains(.command) {
            switch key {
            case "c" where store.translation != nil && store.cursor == nil: store.copyTranslation()
            case "c": store.copyCursorLink()
            case ",": showSettings(.dogbar)
            default: return false
            }
            return true
        }
        switch event.keyCode {
        case 53: close()                      // Esc
        case 125: store.move(1)               // ↓
        case 126: store.move(-1)              // ↑
        case 36, 76:                          // Return, Enter
            if Part.memo.isOn && store.showMemo && store.cursor == nil { withAnimation(.snappy(duration: 0.2)) { store.editingMemo = true } }
            else { store.openCursor() }
        default:
            switch key {
            case "1", "2", "3": store.toggle(Int(key)! - 1)
            case "w" where Part.worktrees.isOn: withAnimation(.snappy(duration: 0.2)) { store.showWorktrees.toggle() }
            case "c" where Browser.chrome.installed: withAnimation(.snappy(duration: 0.2)) { store.choosingProfile = true }
            case "k": withAnimation(.snappy(duration: 0.2)) { store.showKeys.toggle() }
            case "r":
                store.fetch()
                store.fetchUsage(evenIfFresh: true)
            case "f": store.newFinderWindow()
            case "s": store.openShoji()
            case "m" where Part.memo.isOn: withAnimation(.snappy(duration: 0.2)) { store.showMemo.toggle() }
            default: return false
            }
        }
        return true
    }

    /// An accessory app has to activate for its window to take the keyboard. Closing applies the changes.
    /// Shoji's ⌘, opens the Shoji tab; the dog's ⌘, and gear the Dogbar tab; a part not connected, Connections.
    func showSettings(_ tab: SettingsTab) {
        close()
        settings.tab = tab
        settings.reload()
        settings.fetchErrors = (store.error, store.linearError)
        if settingsWindow == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(m: settings, s: store)))
            window.title = "Shoji Settings"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: window, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.applySettings() }
            }
            for (name, object) in [(NSWindow.didResignKeyNotification, window as AnyObject), (NSWindow.willCloseNotification, window), (NSApplication.willTerminateNotification, NSApp)] {
                NotificationCenter.default.addObserver(forName: name, object: object, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.settings.finishSleepDays() }
                }
            }
            NotificationCenter.default.addObserver(forName: NSWindow.didBecomeKeyNotification, object: window, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.settings.askShoji() }
            }
            settingsWindow = window
        }
        NSApp.activate()
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    private func applySettings() {
        syncPartKeys()
        store.fetch()
        store.refreshMeeting()
        store.refreshBranches()
        store.worktrees = listWorktrees()
    }

    /// Text fields get ⌘X ⌘C ⌘V ⌘A ⌘Z and ⌘W only through menu key equivalents; an accessory app never shows the menu.
    private func editMenu() -> NSMenu {
        let main = NSMenu()
        let app = NSMenu()
        app.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "z").keyEquivalentModifierMask = [.command, .shift]
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        for menu in [app, edit] {
            let item = NSMenuItem()
            item.submenu = menu
            main.addItem(item)
        }
        return main
    }

    private func close() {
        panel.orderOut(nil)
        statusItem.button?.highlight(false)
        if noren?.isOpen == true {
            noren?.fold()
            // A Home tile narrows Reviews to its group; a folded island forgets that, or the dropdown would inherit it.
            store.filter = [0, 1, 2]
        }
        askLeft = false
        store.translation = nil
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
    }

    /// Grows downwards from under the dog. From the shortcut on another display, it drops in at that display's top
    /// right, as Control Center does, so it shows even in a full-screen Space.
    private func place() {
        guard let button = statusItem.button, let window = button.window, let dogScreen = window.screen ?? NSScreen.main else { return }
        let size = host.fittingSize
        let mouse = NSEvent.mouseLocation
        let here = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? dogScreen
        let frame: NSRect
        if isDemo || (openedByHotKey && here != dogScreen) {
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

/// Reports SwiftUI size changes, so the panel can be re-hung.
final class Host: NSHostingView<AnyView> {
    var onResize: () -> Void = {}
    override func invalidateIntrinsicContentSize() {
        super.invalidateIntrinsicContentSize()
        DispatchQueue.main.async { [weak self] in self?.onResize() }
    }
}

// --once: the same fetches, printed, for checking the setup and tokens from a terminal.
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
        } else { linearLine = "Linear: not connected" }
        done.leave()
    }

    done.enter()
    fetchPRs { groups, error in
        if let error { FileHandle.standardError.write(Data("error: \(error)\n".utf8)); status = 1 }
        if groups == nil && error == nil { print("GitHub: not connected") }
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

SharedFiles.prepareMemo()

// Login (the LaunchAgent) and Shoji can both start the dog; only the first one stays.
if let id = Bundle.main.bundleIdentifier,
   NSRunningApplication.runningApplications(withBundleIdentifier: id).contains(where: { $0 != .current }) {
    exit(0)
}

let app = NSApplication.shared
let delegate = DogBar()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
