import AppKit

// The user's own setup, from Dogbar's defaults: nothing built in, unset leaves its part empty. Outside main.swift,
// whose top-level names are main-actor isolated, since fetches read these off the main thread.

func setting(_ key: String) -> String { UserDefaults.standard.string(forKey: key)?.trimmingCharacters(in: .whitespaces) ?? "" }

func path(_ key: String) -> String {
    let value = setting(key)
    return value.isEmpty ? "" : (value as NSString).expandingTildeInPath
}

/// `owner:` qualifiers OR together; none means all the token can see.
var owners: [String] { UserDefaults.standard.stringArray(forKey: "githubOwners") ?? [] }
/// Left off the PR chips.
var primaryRepo: String { setting("primaryRepo") }
var team: String { setting("githubTeam") }
var linearInboxURL: String? { setting("linearWorkspace").isEmpty ? nil : "https://linear.app/\(setting("linearWorkspace"))/inbox" }
var worktreesDir: String { path("worktreesFolder") }
/// The first two show.
var watchedClones: [String] { (UserDefaults.standard.stringArray(forKey: "watchedClones") ?? []).map { ($0 as NSString).expandingTildeInPath } }

private var openPRs: String { (["is:pr is:open archived:false"] + owners.map { "owner:\($0)" }).joined(separator: " ") }

/// Unlike `review-requested`, still matches once a review has ended the request; `ReviewQueue` sorts out which still wait.
var involvedQuery: String { "\(openPRs) review-involves:@me -author:@me sort:updated-desc" }

/// `review-requested:@me` matches team requests too; the negation keeps Me and Team apart. A team request on your own
/// PR matches the team search, and you can't review it, so yours show under Own alone.
var queries: [(String, String)] {
    let base = openPRs, team = team
    return [
        ("Me", "\(base) review-requested:@me -author:@me" + (team.isEmpty ? "" : " -team-review-requested:\(team)")),
        ("Team", team.isEmpty ? "" : "\(base) team-review-requested:\(team) -author:@me"),
        ("Own", "\(base) author:@me"),
    ]
}

/// What a click on the meeting tile opens; an app or address not filled in yet, or an app since removed, means Calendar.
enum CalendarClick: String, CaseIterable {
    case calendar, app, web
    var name: String {
        switch self {
        case .calendar: "Calendar"
        case .app: "Another app"
        case .web: "A web address"
        }
    }

    static var current: CalendarClick { CalendarClick(rawValue: setting("calendarClick")) ?? .calendar }

    static func open() {
        switch current {
        case .calendar: openCalendarApp()
        case .app: InstalledApp.launch(setting("calendarApp")) { openCalendarApp() }
        case .web:
            guard let url = webAddress(setting("calendarAddress")) else { return openCalendarApp() }
            InstalledApp.open(url, in: setting("calendarBrowser"))
        }
    }

    private static func openCalendarApp() {
        NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Calendar.app"))
    }
}

/// `calendar.example.com` as typed works too.
func webAddress(_ text: String) -> URL? {
    guard let url = URL(string: text.contains("://") ? text : "https://\(text)"),
          ["http", "https"].contains(url.scheme?.lowercased()), url.host()?.isEmpty == false else { return nil }
    return url
}

/// On unless switched off in Settings; Claude's usage only once switched on, as it runs `claude`.
enum Part: String, CaseIterable {
    case github, linear, calendar, worktrees, memo, usage, branches

    var title: String {
        switch self {
        case .github: "GitHub review queue"
        case .linear: "Linear inbox and assigned work"
        case .calendar: "Next meeting and countdown"
        case .worktrees: "Worktrees"
        case .memo: "Memo"
        case .usage: "Claude usage, on the island's Home"
        case .branches: "Clone branches"
        }
    }

    var key: String { "show" + rawValue.prefix(1).uppercased() + rawValue.dropFirst() }
    var isOn: Bool { UserDefaults.standard.object(forKey: key) as? Bool ?? (self != .usage) }
}
