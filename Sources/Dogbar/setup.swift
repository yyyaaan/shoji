import Foundation

// The user's own accounts and folders live in Dogbar's defaults, never in code: nothing is built in, and anything
// unset leaves its part empty. Read on every use, so a change applies at the next fetch or panel open. Kept out of
// main.swift, whose top-level names are main-actor isolated, since fetches read them off the main thread.

func setting(_ key: String) -> String { UserDefaults.standard.string(forKey: key)?.trimmingCharacters(in: .whitespaces) ?? "" }

func path(_ key: String) -> String {
    let value = setting(key)
    return value.isEmpty ? "" : (value as NSString).expandingTildeInPath
}

/// Orgs and personal accounts alike; `owner:` qualifiers OR together in GitHub search. None: all the token can see.
var owners: [String] { UserDefaults.standard.stringArray(forKey: "githubOwners") ?? [] }
/// Repo whose name is implied and left off the chip. Everything else gets labelled.
var primaryRepo: String { setting("primaryRepo") }
/// `org/team` whose review requests make the Team group.
var team: String { setting("githubTeam") }
/// The workspace's slug in its Linear URLs; the Linear tile opens its inbox.
var linearInboxURL: String? { setting("linearWorkspace").isEmpty ? nil : "https://linear.app/\(setting("linearWorkspace"))/inbox" }
/// Holds `<repo>/<branch>` worktrees.
var worktreesDir: String { path("worktreesFolder") }
/// Local clones whose checked-out branch shows under the PR list; the first two are shown.
var watchedClones: [String] { (UserDefaults.standard.stringArray(forKey: "watchedClones") ?? []).map { ($0 as NSString).expandingTildeInPath } }

/// `review-requested:@me` matches team requests too; the negation keeps the first two counts disjoint.
/// With no team, its query is empty and the Team group stays empty.
var queries: [(String, String)] {
    let base = (["is:pr is:open archived:false"] + owners.map { "owner:\($0)" }).joined(separator: " ")
    let team = team
    return [
        ("Me", "\(base) review-requested:@me" + (team.isEmpty ? "" : " -team-review-requested:\(team)")),
        ("Team", team.isEmpty ? "" : "\(base) team-review-requested:\(team)"),
        ("Own", "\(base) author:@me"),
    ]
}
