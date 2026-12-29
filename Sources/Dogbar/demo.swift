import Foundation

/// `--demo` (Debug only): invented data with the panel open at the screen's top right, for README screenshots
/// (docs/images/README.md); `DOGBAR_DEMO_ICON=<file.png>` also saves the menu bar icon, `--translate` adds a translation.
/// `--island=<stage>` shows the island instead, at `ears`, a tab's name, `translate` (with `--translate`) or `ask`; `--fold` closes either again after a moment.
#if DEBUG
let isDemo = CommandLine.arguments.contains("--demo")
let demoStage: NorenStage? = isDemo ? CommandLine.arguments.lazy.compactMap { argument -> NorenStage? in
    guard argument.hasPrefix("--island=") else { return nil }
    switch argument.dropFirst(9) {
    case "ears": return .ears
    case "reviews": return .tray(.reviews)
    case "worktrees": return .tray(.worktrees)
    case "memo": return .tray(.memo)
    case "keys": return .tray(.keys)
    case "translate": return .translate
    case "ask": return .ask
    default: return .tray(.home)
    }
}.first : nil
#else
let isDemo = false
let demoStage: NorenStage? = nil
#endif

#if DEBUG
extension Store {
    func showDemo() {
        func pr(_ repo: String, _ number: Int, _ title: String, _ decision: String? = nil) -> PR {
            PR(repo: "acme/\(repo)", number: number, title: title, url: "https://github.com", reviewDecision: decision)
        }
        groups = [
            [pr("acme-web", 1287, "Retry failed billing webhooks with backoff"), pr("acme-api", 642, "Paginate the search endpoint")],
            [pr("acme-web", 1290, "Dark mode for the settings page"), pr("design-tokens", 88, "A new spacing scale"),
             pr("acme-web", 1279, "Bump Next.js to 16")],
            [pr("acme-web", 1284, "Login redirect keeps the return URL", "APPROVED"),
             pr("acme-api", 637, "Rate limit the export job", "CHANGES_REQUESTED")],
        ]
        error = nil
        githubConnected = true
        linear = LinearStatus(unread: 3, snoozed: 0, started: 2, todo: 4, backlog: 9)
        linearConnected = true
        calendarAllowed = true
        meeting = Meeting(title: "Design review: onboarding", start: Date().addingTimeInterval(8 * 60 + 30), ordinal: 1)
        worktrees = [
            Worktree(repo: "acme-web", branch: "eng-412-billing-webhook-retry", path: "~/code/worktrees/acme-web/eng-412"),
            Worktree(repo: "acme-api", branch: "eng-398-search-pagination", path: "~/code/worktrees/acme-api/eng-398"),
            Worktree(repo: "acme-web", branch: "fix/login-redirect", path: "~/code/worktrees/acme-web/fix/login-redirect"),
        ]
        showWorktrees = true
        branches = [("~/code/acme-web", "main", nil), ("~/code/acme-api", "eng-398-search-pagination", (ahead: 2, behind: 0))]
        memo = "**Standup** 9.30: demo the webhook retry\n`pnpm test --filter billing`\n"
        lastFetch = Date()
        if CommandLine.arguments.contains("--translate") {
            translate("Huomisen kokous siirtyy kello kahteen. Ota kannettava mukaan.")
        }
        onChange()
    }
}
#endif
