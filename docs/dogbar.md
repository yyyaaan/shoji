# Dogbar

A sitting dog in the macOS menu bar showing your GitHub review queue, plus Linear counts and your worktrees. State is carried by the colour of its collar. The numbers live in the dropdown, not the menu bar. It ships inside Shoji.app as its own process (`Contents/Library/LoginItems/Dogbar.app`), so it keeps running when Shoji quits; its Quit quits Shoji too.

| Collar | Meaning |
|---|---|
| amber | at least one PR is waiting on you personally |
| green | nothing on you, but your team has PRs waiting |
| same colour as the dog, so no visible collar | queue is clear |
| `!` circle replaces the dog | last fetch failed; the reason is in the panel and the tooltip |

## macOS 27

**Menu item images are hidden by default.** `NSMenuItem.image` now honours `preferredImageVisibility`, which defaults to `.automatic` — and AppKit's automatic choice is to hide the image, silently. The glass panel draws its own rows, so it doesn't apply to Dogbar, but it will bite any menu bar tool that puts images in an `NSMenu`.

**Never `cp` over a running binary.** Overwriting a live Mach-O in place corrupts the pages the running process has mapped, and macOS 27 kills it with `OS_REASON_CODESIGNING`, which looks like a signing problem but isn't. `scripts/package.sh --install` replaces the whole app and restarts the dog from the new copy.

## Build and run

Dogbar is the `Dogbar` target in `project.yml`, built with Shoji and embedded in it; its code is `Sources/Dogbar` (`main.swift` holds the data — GitHub, Linear, worktrees, tokens — the status item and the panel controller; `panel.swift` the SwiftUI panel and its `Store`). It starts at login from a LaunchAgent (see Start at login), and a Release Shoji starts it whenever it isn't running; a second copy started either way quits at once, so there's only ever one dog. A Debug Shoji never starts it on its own (only its ⌘, does), so a dev build never adds a second dog: run the Debug one by hand with `open build/Build/Products/Debug/Shoji.app/Contents/Library/LoginItems/Dogbar.app` after quitting the installed dog.

**Identity.** The bundle identifier stays `dev.dogbar` (Debug `dev.dogbar.debug`), dogbar's own from before it joined Shoji, so its defaults carry over. `package.sh` signs it with "Shoji Local" before Shoji itself, so calendar access survives updates; an ad-hoc (CI) build asks again after every update.

## Linear

Linear lives in the big dog tile: the unread count in large type with `Linear` beside it, and under that assigned work as Linear draws its states, a half-filled circle for in progress, an empty one for todo and a dashed one for backlog, each with its number. All three always show so each number keeps its place, zeros faded; a fourth, `moon.zzz` with the snoozed count, joins only while something is snoozed. Hover spells them out. The dog stays at the top of the tile with its collar still telling the PR state. Clicking the tile opens your workspace's inbox (`linearWorkspace`, see Configuration). It lists nothing: the inbox is Linear's job, and most of what lands there duplicates the PR sections above it. The count is deliberately raw rather than "new since you last looked", because the goal is an inbox at zero — at which point any non-zero number is itself the signal, with no bookkeeping needed.

Unread uses `notificationsUnreadCount`, a dedicated scalar. Do not reach for `notifications(filter:)`: `NotificationFilter` has no `readAt` field, so unread cannot be filtered server side and you would be paging the connection and counting client side.

**The snoozed count is best-effort, by necessity.** There is no snoozed scalar, and `NotificationFilter` exposes only `id, createdAt, updatedAt, type, subscriptionType, archivedAt` — no way to filter or order by `snoozedUntilAt`. So it is counted client side from the `linearPageSize` (250) most recently updated notifications, in the same request as the unread count. Once the history is deeper than that page the number is a floor, not a total: an item snoozed long ago can fall outside the window. In practice snoozes are recent and it is correct, but do not treat it as authoritative. It is also the expensive half of the query — 250 rows per poll against one integer.

Assigned counts come from three aliased `issues` queries in the same request, filtered by `assignee: { isMe: { eq: true } }` and workflow state `type` — `started`, `unstarted` (Todo) and `backlog`. Unlike notifications, `IssueFilter` **does** filter server side, so only matching issues come back and counting their ids is exact, not a floor. `IssueConnection` has no `totalCount`, hence counting nodes. They are also nearly free: the three aliases add **4 complexity** against the notification query's 276.

Linear's Reviews view — the one grouping PRs by "Ready to merge", "Created by you" and so on — is **not** reachable. The Query root exposes only `diff(id:)`, no `DiffConnection` type exists, and no `diffs` field hangs off `User`, `Team` or `Organization`. It is a client-side view. The same signal is available from GitHub instead, via `mergeable`, `isDraft` and `statusCheckRollup` on the PR query dogbar already sends.

The Linear fetch is deliberately independent of the GitHub one — separate state, separate error, its own row. A Linear outage leaves the PR counts and the icon untouched, and the collar stays a GitHub-only signal.

The token is a Linear personal API key (Settings → Security & access), read from the keychain item `dogbar`/`linear` (see Token). Linear takes the key in `Authorization` **verbatim, with no `Bearer` prefix**. With no token the tile keeps the dog but shows only "Linear not connected"; a failed fetch shows the error in its place.

## Calendar

dogbar reads calendars through EventKit, so everything in Calendar.app counts, Google accounts included, with no Google API, OAuth or token. The next meeting is the earliest event starting within 24 hours (`meetingLookahead`), or that started under 5 minutes ago (`meetingGrace`, so the reminder does not vanish just as you might be late), that is not all-day, not cancelled and not declined by you. The app asks for full calendar access at launch, once.

The meeting tile spans the panel under the count tiles: the title on the left in two lines at most, and on the right the time to go in large type (`25 min`, `1 h 20 min`, and whole hours from 5 h on) over the start time (`tomorrow 17.10` when it is not today). Click it to open Calendar. From 20 minutes out its circle turns white, Control Center's "on" look, and it follows the bone's colours: a dark glyph to 10 minutes, then the glyph and countdown green, then amber from 2 minutes, reading `now` once it has started.

**The countdown.** From 20 minutes before a meeting a small countdown appears in the menu bar, leading the dog at its feet, in one of three designs: a **filling bone**, an outline that fills from the left like a progress bar; **paw prints** walking up to the dog, three, then two from 13 minutes, then one from 6; or a **ball** rolling up to the dog's paws, its seam turning as it goes. All three share the colours: the menu bar's ink to 10 minutes, green to 2, amber from 2 minutes through the grace minutes after the start, the greens and ambers being the collar's (`collarTeam`, `collarMine`) so the menu bar keeps one palette. **Rotate per meeting** (the default) gives each meeting the next design by its place among the day's meetings (`Meeting.ordinal`, counted from midnight), so one meeting keeps its design for its whole countdown and the next gets the next one. Stages live in `MeetingStage`, designs in `Countdown`. SF Symbols has no bone, so `boneParts` draws one, a shaft and two knobs at each end as separate shapes; outlines and the ball's seam are punched out (`knockout`, `destinationOut`) rather than stroked, which would leave seams where shapes overlap. The paws are the `pawprint.fill` symbol. It shows beside the error icon too, as the calendar does not depend on GitHub, and the status item tooltip gains the meeting line.

Calendar permission belongs to the process macOS holds responsible, and from a terminal that is the terminal, not Dogbar. So `Dogbar --once` prints `Calendar: no access for this process` unless the terminal itself has calendar access.

## Worktrees

The `Worktrees` module at the bottom of the panel is collapsed by default to a single `Worktrees 3 ›` row, and always present: with no worktrees it reads `Worktrees 0` with no chevron; clicking it expands the list in place and the panel grows downwards with it. It starts folded each time the panel opens, and so does the Memo below it in the same module (see Memo). A Focus-style second page (a tile that slides to its own sub-page, as Focus does in Control Center) was tried and dropped: expanding in place proved smoother.

It lists every folder under `<worktreesFolder>/<repo>/<branch>` that holds a `.git` file, rescanned each time the panel opens, so it needs no refresh and costs no API call. Rows are newest first, by the birth time of each worktree's `.git` file, which is written once when the worktree is created. Branches with a slash (`fix/some-thing`) nest a level deeper and are found too. A Linear branch name like `eng-1234-fix-late-upload` shows a branch glyph, `1234` as plain grey text (the Linear issue number, read from the branch name, no lookup; PR numbers keep the chip border so the two never look alike) and the title `fix late upload`; other branches show their full name and no number. With no `worktreesFolder` it lists nothing.

Clicking a row opens the worktree with the chosen editor: `Zed` and `VS Code` open a new window (`zed -n`, `code -n`), while `Zed thread` runs a bare `zed <dir>`, which follows Zed's own `cli_default_open_behavior` setting; with it set to the existing window (Zed asks the first time the CLI opens a folder), the worktree joins the current window's threads sidebar. Earlier Zed versions needed `-e` for this, and from 1.24 `-e` opens a window of its own. launchd has no user PATH, so the CLIs are probed at `/opt/homebrew/bin` and `/usr/local/bin` (and inside the VS Code bundle), falling back to `open -na <App> --args -n <dir>` (`open -a Zed <dir>` for the thread option).

## Footer

Round icon buttons with no labels, their names in tooltips. On the left, the Chrome profile button first, then a settings button (sliders) holding Settings… and every quick preference in one menu, in three sections: **Open links in** (System browser, the macOS default, Edge, Chrome or Safari, listing only the ones installed), **Open worktrees in** (Zed, Zed thread or VS Code) and **Meeting countdown** (see Calendar), then a keyboard button for the Keys module (see Keyboard). The Chrome button stays apart from the menu because it launches something rather than setting a preference. On the right, a `…` button opens in place into refresh and quit: both are rare (R refreshes, and the panel refreshes itself), and folding quit away makes it a deliberate two clicks. Quit asks Shoji to quit (a distributed notification, `fi.yan.shoji.quitAll`), so Shoji's own check can still ask about anything running; Shoji quits the dog only once its own quit goes through, so cancelling keeps both. Without a running Shoji the dog just quits. It folds back whenever the panel reopens. The last update time sits as small faint text in the top-right corner of the dog tile. Choices persist in the `dogbar` defaults domain (`defaults write dogbar browser chrome`, `defaults write dogbar editor code`, the thread option being `zed-thread`; `defaults write dogbar countdown paws`, with `bone`, `paws`, `ball` or `rotate`). Links and worktrees default to the first option, the countdown to rotate. A browser that has since been uninstalled falls back to the system default.

## Chrome profiles

A round person button in the footer, next to the browser and editor buttons, lists your Chrome profiles; picking one opens a Chrome window in that profile (`open -na "Google Chrome" --args --profile-directory=<dir>`, which Chrome hands to the running instance). The button only appears when Chrome is installed.

dogbar never reads Chrome's own data. macOS guards `~/Library/Application Support/Google/Chrome` from other apps ("access data from other apps"; even listing the folder is refused), and a self-built binary like dogbar would be re-prompted after every rebuild, since each build is a new code signature. Instead, run `scripts/sync-chrome-profiles` once in your own terminal: the terminal asks for access once, and the script copies just the profile directory and name (no emails) to `~/.config/dogbar/chrome-profiles`, one `<directory>\t<name>` line each, sorted by name. dogbar re-reads that file every time the panel opens. Run the script again after adding, removing or renaming a profile. Until it has run, the menu says so.

## Token

Tokens come only from the keychain: generic passwords with service `dogbar`, account `github` or `linear`. Store one with `security add-generic-password -s dogbar -a github -U -w`, giving `-w` last with no value so `security` prompts for it and the token stays out of your shell history. Dogbar reads them by shelling out to `/usr/bin/security`, the binary that created them, so the default ACL already grants access without a prompt, from a LaunchAgent or login item too. `-A` is not needed and would let any process read the token silently.

For GitHub, create a **classic** PAT at `https://github.com/settings/tokens/new?scopes=repo,read:org&description=dogbar`. It needs `repo` (private repos) and `read:org` (team review requests). Fine-grained PATs need org-owner approval before they can see org repos, so classic is the path of least resistance.

## Using the panel

Clicking the dog drops a Liquid Glass panel in the Control Center style, laid out as rounded modules:

- **Linear tile** (the big one with the dog), described above, beside two small tiles for `Me` (person icon, review requested from you personally) and `Team` (people icon), their circles in the system accent colour while the count is non-zero. Clicking Me or Team shows only that group in the PR list and outlines the tile; clicking it again brings everything back. `Own` has no tile; its count lives in its filter pill.
- **Meeting tile**, full width, described under Calendar.
- **PR list.** All open PRs in one list, Me first, then Team, then Own, in a smaller grey font so the list reads as quieter than the tiles. Groups are told apart by an icon inside the PR chip, never by colour: a person for Me, a pencil for Own, and nothing for Team, the unmarked default. The `Me`, `Team` and `Own` pills above the list are filters, all on by default; click one to hide or show that group. They read like a checklist: an outlined pill is included, a grey filled one with faded text is left out. The filters are kept while dogbar runs but reset to all on at restart, so a forgotten filter cannot hide PRs for long. Past 9 rows the list scrolls rather than growing the panel. `All Team PRs on github.com` appears only when a group hit the 30-PR fetch limit.
- **Branches** in one quiet line under a hairline at the bottom of the PR list: what the first two clones in `watchedClones` have checked out, no names or icons, the first from the left and the second from the right (say a scratch clone and one that should stay on `main`), each trimmed as needed (hover for which is which). A feature branch is in the brighter grey and `main` dimmer, so a forgotten one stands out; a clone that is missing leaves its side empty rather than letting the other slide across. Each branch carries `↑2 ↓6`, commits ahead of and behind its upstream, only the non-zero halves and nothing when level or without an upstream (an unpushed branch). The counts never trim and stay bright even beside a dim `main`, since being behind is the news. They come from `git rev-list --left-right --count HEAD...@{upstream}` run off the main thread when the panel opens, so they are as fresh as the clone's last fetch: dogbar never fetches, which would touch the network and the repo's refs. Read straight from `.git/HEAD` each time the panel opens, no git process; a detached HEAD shows its short hash, and a folder that is not a clone is left out. `--once` prints the same as `Branch:` lines.
- **Worktrees** tile and the **footer**, described in their own sections.

The chip omits the repo name for `primaryRepo` (your day-to-day monorepo) and labels every other repo, so its PRs read as a bare `5886` while a side repo reads `tools 6`. On your own PRs the chip's fill carries the review decision: green approved, red changes requested, the plain outline while review is pending. `--once` prints `✓` and `✗` instead, since a terminal has no fill colour. It is limited to your own PRs, where it tells you whether a PR is ready to merge; on the `Me` and `Team` lists it would be noise.

**Right-click a PR** for `Ignore this PR` and `Copy link`. Ignored PRs stop counting toward the collar colour and disappear from the list; an `n ignored` menu at the right of the filter pills restores them. The ignore list is a plain text file at `~/.config/dogbar/ignore`, one `owner/repo#number` per line, `#` for comments. It is re-read on every panel open and every fetch, so editing it by hand works and takes effect immediately.

Esc, a click anywhere outside dogbar, clicking the dog again or switching Space closes the panel. Opening a link or a worktree closes it too. Unlike the old menu it keeps updating while open: a refresh redraws it in place.

## Keyboard

**⌃⌥D** ("D for dog") toggles the panel from anywhere, set by `hotKeyCode` and `hotKeyModifiers` at the top of `main.swift`. It is a Carbon hot key (`RegisterEventHotKey`), the one global-shortcut API that needs no Accessibility or Input Monitoring permission and works from a bare binary. `fn` cannot be part of an app's shortcut — only macOS itself gets fn combos — so it uses ⌃⌥, which macOS leaves free (⌥⌘D hides the Dock, ⌃⌘D looks a word up). Opened from the shortcut on a display other than the dog's, the panel drops in at that display's top right, as Control Center does, so it appears where you are even in a full-screen Space with the menu bar hidden; on the dog's display it hangs under the dog, kept on screen when a full-screen Space has hidden the menu bar. It never activates dogbar, so closing it leaves you in the same app and Space.

While the panel is open: **↑↓** move a highlight through the PR rows and then the worktrees (when expanded), **↩** opens the highlighted one, **⌘C** copies its link, **1 2 3** toggle the Me, Team and Own filters, **W** expands or collapses worktrees, **C** then a number opens Chrome in that profile, **K** shows or hides the Keys module, **M** folds or unfolds the Memo (where **↩** starts editing while nothing is highlighted), **R** refreshes, **⌘,** opens Settings, **F** opens a new Finder window and closes the panel, and **Esc** or ⌃⌥D again closes it. The highlight starts hidden and appears on the first arrow press; the list scrolls to follow it. These are plain key events to the panel, which is the key window, so they need no permission either. **C** is a mode rather than a chord: it slides open a `Chrome` module above the footer listing the profiles numbered 1–9 (the same numbers the footer menu shows), and the next key decides — a digit opens Chrome in that profile and closes the panel, anything else (Esc, C again, any letter) just closes the module. **F** asks Finder to `make new Finder window` over Apple events rather than opening a folder, because opening a folder only raises a window already showing it; the new window lands wherever Finder's "New Finder windows show" setting says. The first press makes macOS ask whether dogbar may control Finder (the reason is `INFOPLIST_KEY_NSAppleEventsUsageDescription` in `project.yml`), and the answer sticks because the signature is stable; if it is refused, F falls back to opening the home folder. That keeps plain 1 2 3 for the filters the rest of the time and makes it impossible to get stuck in the mode; the rows are clickable too. Numbers follow the order of `~/.config/dogbar/chrome-profiles`, which `sync-chrome-profiles` sorts by name. Verified end to end with System Events keystrokes: C grows the panel by the module and x shrinks it back, after which 1 toggles a filter again rather than launching a profile; ⌃⌥D opens and closes the panel, W and 2 resize it as expected, Esc closes it.

**The Keys module.** The keyboard button in the footer, or **K**, slides open a module above the footer listing the shortcuts that keep slipping the mind, in groups, each in two columns of key cap and label: first your own lists, then **Dogbar** (its own keys above). Your lists are plain text in `keys.txt` in Shoji's support folder (`# Group`, then a line per shortcut: the keys, two spaces or a tab, what they do), shared with Shoji's ⌘/ sheet and reread each time the panel opens; both show the first 24 keys and say how many more; Settings › Your shortcuts and the sheet's "Edit your lists" open it in TextEdit. Until it exists, a starter list: **Mac** (`fn⌃F3` Dock, macOS's own "Move focus to the Dock", ⌃F3 with fn because the F-row defaults to media keys) and **Zed** (files, git and agent panels, docks, zoom, tabs, agent diff, file finder, command palette, back and forward), `PersonalKeys.starter` in `Sources/Shared`. The dog's own list is `DogbarKeys.panel` beside it. Modifiers go in Apple's order, ⌃ ⌥ ⇧ ⌘, and labels stay to a word or two so two columns fit. It closes when the panel does. Verified with System Events: K grows the panel from 409 to 775pt and K again shrinks it back.

**The Memo.** One quick note, kept lean on purpose. It shares the Worktrees module as its lower half, under a hairline, and like Worktrees it starts folded every time the panel opens: folded it is a single `Memo` row with the memo's first line as a faint hint, and clicking the row or **M** unfolds it. Unfolded it shows the memo rendered as inline Markdown with SwiftUI's own parser (`inlineOnlyPreservingWhitespace`): **bold**, *italic*, `code` and links, line breaks kept, list dashes left as typed; headings, tables and checkboxes are deliberately out, since anything bigger belongs in a real Markdown editor. Clicking it, or **↩**, switches in place to the raw text in a monospaced editor, and **Esc** switches back. The text is Shoji's scratchpad too (⇧⌘K): one file, `memo.md` in Shoji's support folder (`SharedFiles.memo`), saved on every edit and reread each time the panel opens, so edits made in Shoji or elsewhere show up. Whichever app starts first after the update makes it from the two old notes, Shoji's `scratchpad.txt` and dogbar's `~/.config/dogbar/memo.md`, joined; the old files stay untouched. Debug builds use `Shoji-Debug/memo.md` and only join the Debug scratchpad; the `TextEdit` button under it opens the file in TextEdit (creating it first if needed), which treats `.md` as plain text. The text grows up to about twelve lines, then scrolls; its height is measured rather than left to `ViewThatFits`, which judged the text before it wrapped and cut it short. While editing, every key goes to the text, so the panel's letter keys and ⌘C stop being shortcuts, and since dogbar has no main menu to map them, ⌘X ⌘C ⌘V ⌘A ⌘Z (⇧⌘Z redo) are passed to the text view by hand. Verified with System Events: M grows the panel, ↩ then `abc fkr` types those letters without triggering Finder, Keys or refresh, ⌘A plus typing replaces the text and lands in the file, ⌘Z undoes it, the first Esc leaves editing with the panel still open and the second closes it; M and W each grow the panel, and reopening it brings both back folded.

## The panel, technically

It is a borderless, non-activating, transparent `NSPanel` at `.popUpMenu` level, and it copies Control Center's recipe, worked out from screenshots of Control Center over a dark wallpaper and over a white page. Control Center is not doing anything a regular app cannot: Liquid Glass samples the live backdrop for any window. It does three things, and dogbar does all three. First, dark appearance always (`panel.appearance = .darkAqua`), so the modules are the dark variant of glass — mid-grey over a white page, smoky and refracting over a dark wallpaper — whatever the system setting. Second, white labels in three grades (`ink` in `panel.swift`: titles white, detail lines 85%, hints 60%), set once on the root through `foregroundStyle(_:_:_:)`. Third, an invisible frame: a soft shade behind the modules (`Shade`, black at `shadeStrength` 22%, blurred so it fades to nothing at the edges) that calms whatever the panel opens over without ever reading as a box. Each module and round button sits on its own piece of `.regular` glass (`moduleGlass`) with a faint white hairline, and active tile icons are a white disc with a coloured glyph as Control Center draws an enabled Wi-Fi toggle.

Three traps found on the way, each verified by capture. **Glass goes behind the content, as a layer** (`.background(Color.clear.glassEffect(...))`): glass applied to the content blends that content's own text and icons into the backdrop, turning white discs grey and see-through. **No `GlassEffectContainer`** around background-layer glass: the container hoists every glass shape into one layer drawn on top, and the whole panel rendered as empty grey modules with no text. **No `NSVisualEffectView` backdrop**: a `.behindWindow` blur view in this panel drew as a flat grey box rather than a blur, and below full alpha it simply mixed in the sharp desktop; the SwiftUI shade does the job without either problem. The shade's inset and blur radius are matched to the 20pt margin, because a blur that reaches the window edge is clipped into a visible straight line. The window has no shadow (`hasShadow = false`). Earlier rounds tried a glass frame with lighter modules, a clear frame with frosted cards, frameless clear modules with dark text, and smoked clear glass with white ink.

**Checking the real look without screen recording permission.** Offscreen `ImageRenderer` cannot show glass at all, and `CGWindowListCreateImage` is obsolete and returns nothing on macOS 27. But ScreenCaptureKit's `SCShareableContent.currentProcess` lets a process capture its own windows with no permission. A small harness (dogbar's `snapshot.swift`, not in this repo) that opens a test window (a white text page, or a striped dark wallpaper), hangs the real `PanelView` over it in the same kind of panel, and calls `SCScreenshotManager.captureImage` with `SCContentFilter(display:including:)` over those two windows produces a true composite, glass refraction included. That is how every trap above was seen and fixed. Non-activating means opening it does not pull focus from the app you are in. It overrides `canBecomeKey`, since a borderless panel otherwise never receives key events and Esc would never arrive. Clicks outside are caught with a global `NSEvent` mouse-down monitor, which needs no Accessibility permission (only global key monitoring does); a global monitor never sees dogbar's own clicks, so clicking the dog toggles rather than closing and reopening. The hosting view reports size changes through `invalidateIntrinsicContentSize`, and the panel is re-hung with its top edge fixed under the dog, so it grows downwards when the worktree list expands or a refresh adds rows.

**Offscreen renders cannot show glass.** `ImageRenderer` drops everything inside a `.glassEffect` — even `.identity` — and returns only the backdrop. `panel.swift` has a `panelGlass` switch; set it to `false` in a render harness to get a flat fill instead, which is how layout changes can be checked without screen access.

## Checking it from a terminal

```bash
/Applications/Shoji.app/Contents/Library/LoginItems/Dogbar.app/Contents/MacOS/Dogbar --once
```

Runs exactly the same token lookup, query and filtering as the menu bar, and prints the counts, chip text and PR titles to stdout. The bracketed value is literally what the panel renders in the chip, so it doubles as a way to check chip formatting without opening the panel. This is the first thing to run when something looks wrong.

## Start at login

`scripts/package.sh --install` writes `~/Library/LaunchAgents/dev.dogbar.plist` (`RunAtLoad`, no `KeepAlive`, so Quit sticks) pointing at the dog inside `/Applications/Shoji.app`, and boots it out and in again, restarting the dog from the new copy. It takes standalone dogbar's label, so it replaces that LaunchAgent: two would mean two dogs. To remove it, `launchctl bootout gui/$(id -u)/dev.dogbar && rm ~/Library/LaunchAgents/dev.dogbar.plist`. Reading the keychain from a LaunchAgent works with no access prompt.

## Configuration

**Settings** (⌘, in the panel or in Shoji, or Settings… in the footer's sliders menu) is the one place for setup, and its empty state is the first-run guide; there is no bundled defaults file or onboarding screen. It's an ordinary window (the panel closes for it), and closing it fetches again with what changed.

- **Connections:** GitHub and Linear each read Connected or Not connected, the latter with the `security add-generic-password` line to copy, a link to where the token is made, and Check Again. Calendar reads Allowed, offers Allow… while macOS hasn't asked, and Open System Settings after a no, since macOS asks only once.
- **Show:** each part of the panel on or off: GitHub review queue (Me and Team tiles, PR list, collar), Linear, next meeting and countdown, worktrees, memo, clone branches. A part switched off isn't fetched and leaves no trace.
- **GitHub, Linear, Folders:** the setup below.

**Not connected is not an error.** A missing token or calendar access leaves the part's place empty but for one quiet note where it would be ("GitHub not connected" in the PR list, "Linear not connected" in the dog tile, "Calendar not allowed" in the meeting tile), and a click on the note opens Settings. The `!` dog is kept for a fetch that failed.

Your accounts and folders are never in the code: they live in Dogbar's defaults (`dev.dogbar`, Debug `dev.dogbar.debug`), with nothing built in, and anything unset leaves its part empty. They are read on every use, so a change applies at the next fetch or panel open. `defaults write` works too:

| Key | Type | What | Unset |
|---|---|---|---|
| `githubOwners` | array | orgs and accounts whose PRs count (`defaults write dev.dogbar githubOwners -array my-org me`) | everything the token can see |
| `githubTeam` | string | `org/team` whose review requests make the Team group | no Team group; Me includes team requests |
| `primaryRepo` | string | the repo whose name the chip leaves off | every chip is labelled |
| `linearWorkspace` | string | the slug in your Linear URLs; the Linear tile opens its inbox | the tile opens nothing |
| `worktreesFolder` | string | the folder holding `<repo>/<branch>` worktrees (`~` allowed) | no worktrees row |
| `watchedClones` | array | clones whose branch shows under the PR list, first two shown | no branch line |
| `showGithub`, `showLinear`, `showCalendar`, `showWorktrees`, `showMemo`, `showBranches` | bool | the parts under Show | on |

Settings has a small main menu of its own (never shown, Dogbar being an accessory app), so ⌘X ⌘C ⌘V ⌘A ⌘Z and ⌘W work in its fields; the panel's own keys still come first through its key monitor.

Tuning stays in code: `refreshInterval` (300s), `menuOpenMinAge` (30s, the age below which opening the panel will not trigger a refetch), `perQueryLimit` (30), `iconSize` (20pt), `collarTeam`, `collarMine` and `iconOpacity` (1.0, applied to the status item so the icon stays ambient rather than alert-like — error state ignores it and renders at full strength) at the top of `main.swift`; `panel.swift` adds `groupStyle` (each group's label, tile icon and chip icon) and `listMaxRows` (9, the PR rows shown before the list scrolls).

## The dog

The icon is `dog.png`, hand-supplied line art of a sitting dog with a coloured collar. It is not an SF Symbol and not drawn in code — earlier attempts at both were abandoned, since SF Symbols' `dog` is a full-body terrier that turns to mush at menu bar size, and hand-drawn beziers kept reading as a cat.

**One master image serves every state.** The collar is the only saturated region in the artwork, so saturation alone identifies it — pixels above a saturation threshold become the state colour, everything else becomes the body colour. That is why there is no need for separate `dog_white.png` and `dog_amber.png` files: they cannot be told apart programmatically anyway, since a white collar has no saturation to distinguish it from the pale halo baked into the source art.

The black outline becomes the body colour with its **darkness used as opacity**, which cleanly discards that halo and keeps the anti-aliasing intact. For the clear state the collar is simply painted the body colour, so it vanishes into the line art.

**The lean.** `dogImage` finishes by shearing the dog forward (`lean`, 0.18), towards where it looks, with the feet kept on the ground. A shear rather than a rotation, because a rotated dog has to shrink to fit the menu bar's height; chosen from live previews of 8° and 15° rotations either way against the shear. The panel's dog tile uses the same image, so both lean.

The recoloured result cannot be a template image — a template is single-colour by definition, which is the whole thing the collar is working around. So the body colour is chosen per appearance instead, read from the status item button's `effectiveAppearance`: white on a dark menu bar, black on a light one.

### Regenerating the artwork

`dogasset.swift` is generated, holding `dog.png` (not in this repo) downscaled to 256px as base64. After changing `dog.png`:

```bash
sips -Z 256 dog.png --out /tmp/dog256.png
printf '// Generated from dog.png — see README. Do not edit by hand.\nlet dogPNGBase64 = "%s"\n' "$(base64 -i /tmp/dog256.png | tr -d '\n')" > Sources/Dogbar/dogasset.swift
```

Any replacement art needs the same two properties: a transparent background, and exactly one saturated region for the collar. Margins do not matter: `dogMaster` crops the transparent border at load time and the icon keeps the trimmed aspect ratio at a fixed 20pt height. That crop is most of why the current dog reads larger than the old one — untrimmed, a drawing with a typical border fills only ~70% of the icon height. Dials: `iconSize` (20pt), `collarTeam`, `collarMine` and `iconOpacity` (1.0).

## Scope

`githubOwners` is a list, and `owner:` qualifiers OR together in GitHub search, so the same qualifier covers both an organisation and a personal account, and listing both searches both (verified additive). With none, the search covers everything the token can see. Private repos are included as long as the token carries `repo`.

Widening the scope costs nothing: it is the same single GraphQL request with the same three aliases, only the query strings change. Note that `Me` will not pick up your personal repos in practice, since GitHub does not let you request yourself as a reviewer — the widened scope shows up under `Own`.

## Refresh behaviour

A 300s timer with 30s tolerance, plus a fetch on `NSWorkspace.didWakeNotification` because timers do not fire while the machine is asleep, plus a fetch when you open the panel if the data is more than 30s old.

Rate limits are nowhere near the constraint, measured against the real queries: one GitHub GraphQL fetch costs **1 point** of 5,000/hour, and one Linear fetch costs **276 complexity** of 3,000,000/hour and 1 request of 2,500/hour. At 300s that is well under 1% of every budget, so the interval can go lower still if you ever want it to — a 60s poll would stay under 3%.

## The one real gotcha

`review-requested:USERNAME` returns both direct requests *and* team requests, so without the `-team-review-requested:` exclusion on the first query the "waiting on me" and "waiting on team" counts double-count each other. The exclusion works in practice but is not explicitly documented by GitHub. If it ever breaks, fall back to plain `review-requested:@me` and treat the team count as an overlapping superset.

## Not built

Listing PRs is done; an "approved and mergeable" fourth count, notifications when the personal queue crosses a threshold, restricting polling to working hours, and retry/backoff on network failure are not. On a failed fetch it shows the error dot and waits for the next tick. Untested with multiple GitHub accounts or multiple orgs.
