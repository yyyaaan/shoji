# Dogbar

A sitting dog whose collar tells your GitHub review queue, with Linear counts, your next meeting, worktrees, a memo, Claude's usage and your shortcut lists behind it. On a MacBook it lives at the notch, in an island called Noren; elsewhere, or if you prefer, in the menu bar with a Liquid Glass dropdown. It ships inside Shoji.app as its own process (`Contents/Library/LoginItems/Dogbar.app`), so it keeps running when Shoji quits; its Quit quits Shoji too.

| Collar | Meaning |
|---|---|
| amber | at least one PR is waiting on you personally |
| green | nothing on you, but your team has PRs waiting |
| none (the dog's own colour) | queue is clear |
| `!` circle in place of the dog | the last fetch failed; the reason is in the dropdown and the tooltip |

## What it shows

The same modules in both forms: tabs in the island, top to bottom in the dropdown.

- **Linear:** the unread count and assigned work in Linear's own glyphs (in progress, todo, backlog, and snoozed only when there is some). A click opens the Linear inbox. The count is deliberately raw: the goal is an inbox at zero.
- **Me and Team:** PRs waiting for your approval and for your team's. Me holds what was asked of you by name or what you reviewed without approving, Team the rest. A PR stays until you or a team member approve it: a comment or Request changes keeps it, a dismissed approval or a new request brings it back, a withdrawn request drops it, and an outsider's approval doesn't count. A PR nobody asked you or the team about stays out, and another team's request shows only until its first review. Without a team only your own approval counts, and what one of your teams was asked stays once you review it. Your own PRs show once, under Own, even when your team is asked to review them.
- **Meeting:** the next meeting within 24 hours (or started under 5 minutes ago), not all-day, cancelled or declined, with the time to go. A click opens Calendar, or the app or web address set in Settings.
- **PR list:** Me, Team, then Own, told apart by the chip's icon, never colour. The `Me`, `Team`, `Own` pills are filters (kept while the dog runs in the dropdown, full again each time the island opens and on ⌃⌥P). On your own PRs the chip's fill is the review decision: green approved, red changes requested. The primary repo's name is left off its chips. The island ends each row with the lines the PR changes (`+214 −37`); the dropdown keeps them for the row's tooltip. Right-click a PR to ignore it or copy its link; ignored PRs (`~/.config/dogbar/ignore`, one `owner/repo#number` per line) stop counting until the `n ignored` menu restores them. Past 9 rows the dropdown's list scrolls.
- **Branches:** one quiet line with what the two watched clones have checked out, `main` dimmer so a forgotten feature branch stands out, and `↑2 ↓6` against the upstream as of the clone's last fetch (the dog never fetches).
- **Worktrees:** every `<repo>/<branch>` under the worktrees folder, newest first; Linear branch names (`eng-1234-fix-late-upload`) show their issue number and a readable title. A click opens it in Zed, a Zed thread (`zed <dir>`, following Zed's `cli_default_open_behavior`) or VS Code.
- **Memo:** one note, shared with Shoji's scratchpad (⇧⌘K), shown as inline Markdown; ↩ or a click edits the raw text, Esc leaves. TextEdit opens the file.
- **Claude usage** (off until switched on; the island's Home only): the 5-hour session and the week of your Claude plan, in one of three drawings, another each time the island opens (**Surprise me**) unless one is chosen. **The walk:** the dog nears a torii as the session is used, the sun is the time gone by (a dog ahead of it is going too fast), and seven stepping stones are the week. **The rice bowl:** what's left, not what's used, with seven onigiri for the week. **The ink circle:** closes as the session is used, its red seal the time gone by. From 80% a number turns amber, the session's with a `!`. Hovering lists every limit by name with its reset; a model's own week (Fable's) shows only there.
- **Keys:** your shortcut lists, then the dog's own; see Shortcut lists.
- **Buttons:** Chrome profiles, Shoji (Hachi's head: brings Shoji forward, starting it if needed), Keys in the dropdown, and `…` for Settings, refresh and quit. Quit asks Shoji to quit (the distributed notification `fi.yan.shoji.quitAll`), so Shoji can still ask about anything running, and Shoji takes the dog along only if its own quit goes through; with no Shoji running, the dog just quits.

Both forms update in place while open and close on Esc, a click outside, the dog again or a Space switch.

## Noren, the island

What a display with a notch shows (noren, 暖簾, the split curtain in a shop's doorway), unless Settings › Dogbar › Show as says Dropdown.

- **At rest** it is two ears on the notch, black like it: the dog with its collar on one side (the `!` circle after a failed fetch), and on the other the meeting countdown, only while one shows, so nothing of the menu bar is covered for nothing else. The window is exactly that large and never takes the keyboard. Settings › Dogbar › The dog sits says where: left of the notch (a new install), right of it, where its ear covers a status item that reaches the notch, or in the menu bar, the dog and its countdown among the status items and the notch bare until the tray opens.
- **Open** (a click on the dog, at the notch or kept in the menu bar, or ⌃⌥D with the pointer on that display) it grows into a tray 250 pt to each side of the notch and as far down as its content. Left of the notch: the dog, the tabs and Ask Hachi (the paw). Right: the countdown, the last update time, Keys and the buttons. A dog resting on the right stays there, at the tray's far end, and the countdown is left of the notch. It shows on every Space and over full-screen apps.
- **Tabs:** **Home**, **Reviews** (the PR list and the branch line), **Worktrees**, **Memo** and **Keys**. A part switched off in Settings leaves its tab.
- **Home:** Linear, the Me, Team and Own tiles (a click opens Reviews with that group; the green number after Own is how many of yours are approved, gone at none) over the next meeting, and a card of four pages: the memo's first lines and Claude usage's three drawings. A click turns to the next page and round again; a scroll moves through them and stops at the ends. Dots at the right edge: Memo, Claude usage (the longer is on show) and a hollow one that tucks the card away, its room going to the tiles. Memo or Claude usage is remembered, the drawing only until the island next opens. A part switched off in Settings leaves its dot; with the memo alone, a click edits it in its tab.
- **Look:** raised black tiles, not glass, since the island continues the notch, which is hardware black and has nothing to see through. Open, an aurora runs along its sides and lower edge, a slowly turning line of colour with a soft glow (still with Reduce Motion), so the black doesn't melt into a dark window; the colours mean nothing. The ears have none: at rest the island is the notch.
- **Ask Hachi** (⌃⌥L from any app, A, or the paw): Shoji's ⌘L field in the tray, with the same command (Settings › Shoji) and recent questions, run by the dog, so it works with Shoji closed. Return asks, ⌥Return adds a line; a short reply folds the island after two seconds, a longer one or a failure stays. While a command runs only Esc stops it: the tabs and every other way of closing beep, and leaving (a click elsewhere, ⌘Tab, a Space switch) keeps the island open, the answer waiting until you are back at it (a click on it, or ⌃⌥L).
- **Shoji's ⌘L** opens the same field while the island shows on the display Shoji's window is on, and closes it again. Shoji asks the dog, which answers only when its island took the key; with no answer in a third of a second Shoji opens its own field.
- **Other displays:** the island lives on the display with the notch. While any display without one is connected, the menu bar dog stays too, with its dropdown, and ⌃⌥D opens whichever belongs to the display the pointer is on. With no notch at all (lid closed, a desktop Mac) the dropdown is all there is. ⌃⌥L is the dog's only while the island shows.

## The dropdown

Click the menu bar dog or press **⌃⌥D** anywhere: Control Center style glass modules under the dog, the dog tile on top (the dog, the last update time, Linear). A click on the Me or Team tile shows only that group; again brings the rest back.

## Keys

- **From any app:** ⌃⌥D opens the dog and ⌃⌥T translates (below); **⌃⌥P** opens the whole PR list with its first PR picked, so ↩ opens it; **⌃⌥M** opens the memo ready to type at its end; ⌃⌥L asks Hachi, while the island shows. Each goes to the island or the dropdown as ⌃⌥D does, or uses the one already open, and the same key again closes (⌃⌥P and ⌃⌥M only once the list or the memo is as they leave it). While a command of Ask Hachi's runs they beep. With the review queue or the memo switched off in Settings, its key is left to other apps.
- **The picked row** is the PR or worktree itself, not its place: a refresh that moves the rows moves the pick along, and one that takes it off the list leaves nothing picked.
- **Both:** ↑ ↓ move through PRs then worktrees, ↩ opens, ⌘C copies the link (the translation while one shows and no row is picked), C then a digit opens Chrome in that profile, F a new Finder window, S Shoji, R refreshes, ⌘, Settings, Esc closes.
- **Dropdown:** 1 2 3 toggle the filters; W, M and K show worktrees, the memo and the keys.
- **Island:** ← → go around the tabs; P opens Reviews with the whole list, 1 2 3 with that group alone (on Reviews they toggle the filters); ↓ on Home walks into Reviews; W, M and K open their tabs; P, W, M or K again returns Home; A asks Hachi.

## Translate

**⌃⌥T** anywhere shows the clipboard's text translated into English: alone in the island's tray, or as a module on top of the dropdown (added to one already open). Only that shortcut shows it, closing forgets it, and ⌃⌥T again closes. The translation is Apple's, on this Mac: the language comes from the text (NaturalLanguage) and the pair's model from System Settings › General › Language & Region › Translation Languages, so nothing leaves the Mac and a pair not downloaded says so. English text reads "Already in English"; what a password manager marks as concealed or transient is neither shown nor translated. The original shows dimmed below, the first 5,000 characters of a longer clipboard. ⌘C (or Copy) copies the translation.

**Translate using Google** under it sends that text to Google and adds Google's translation: the only way it leaves the Mac, and only on that click. It's the keyless endpoint Google's own widgets use (`translate.googleapis.com/translate_a/single?client=gtx`, the text in a POST body), unofficial, so a failure offers Open Google Translate instead, the page empty and the text on the clipboard to paste, which keeps it out of the browser's history. Neither text is saved or logged.

## The countdown

From 20 minutes before a meeting a small countdown shows beside the notch, across from the dog, or leads the dog in the menu bar: a bone filling up, paw prints walking up to it (3, 2, 1), or a ball rolling to its paws. It's in the menu bar's ink, green from 10 minutes, amber from 2 through the grace minutes, the collar's own colours. **Rotate** (the default) gives each meeting the next design by its place in the day.

## Settings

**⌘,** in the dog or in Shoji, or Settings under `…`. One window, Shoji Settings, with three tabs: **Shoji** (Hachi on finishes, notifications, Ask Hachi's command, sleeping agents, what opens .md links, the container hooks to copy; see `ShojiOptions`), **Dogbar** and **Connections**. Shoji's ⌘, opens Shoji, the dog's ⌘, and gear Dogbar, a "not connected" note or the calendar tile Connections, whose empty state is the first-run guide.

**Connections:**
- **GitHub, Linear and Calendar:** GitHub and Linear read Connected, Not connected, or Token found when the last fetch failed (with its error), the last two with the line to store a token, a link to make one, and Check Again. Calendar reads Allowed, Allow… while macOS hasn't asked, or Open System Settings after a no (macOS asks only once).
- **GitHub, Linear:** owners, team, primary repo and workspace, the setup below.

**Dogbar:**
- **Show:** each part on or off: GitHub review queue (tiles, list, collar), Linear, meeting and countdown, worktrees, memo, Claude usage, clone branches. A part switched off isn't fetched. All start on but Claude usage, which runs `claude`.
- **Show as:** the island at the notch, which a new install shows, or the dropdown under the menu bar dog. With the island, **The dog sits** left of the notch, right of it, or in the menu bar, the notch bare at rest.
- **Panel:** links in which browser, worktrees in which editor, the countdown design, and Claude usage's drawing while it's on.
- **Click on the next meeting:** Calendar, another app, or a web address in a browser of its own, apart from the other links. Until it's filled in, or when the app is gone, Calendar opens.
- **Your shortcuts:** opens `keys.txt` in TextEdit.
- **Folders:** the worktrees folder and the two watched clones, the setup below.

**Not connected is not an error:** the part's place stays empty but for one quiet note ("GitHub not connected"), which opens Settings. The `!` dog is only for a failed fetch.

Your accounts and folders are never in the code. They live in Dogbar's defaults (`dev.dogbar`, Debug `dev.dogbar.debug`) with nothing built in, read on every use; `defaults write` works too:

| Key | Type | What | Unset |
|---|---|---|---|
| `githubOwners` | array | orgs and accounts whose PRs count | everything the token can see |
| `githubTeam` | string | `org/team` whose review requests make the Team group | no Team group |
| `primaryRepo` | string | the repo left off the chips | every chip labelled |
| `linearWorkspace` | string | the slug in your Linear URLs, for the inbox link | the tile opens nothing |
| `worktreesFolder` | string | holds `<repo>/<branch>` worktrees (`~` allowed) | no worktrees |
| `watchedClones` | array | clones whose branch shows, first two | no branch line |
| `showGithub` … `showBranches` | bool | the parts under Show | on, `showUsage` off |
| `browser`, `editor`, `countdown` | string | Settings › Dogbar › Panel | system, `zed`, `rotate` |
| `form` | string | `dropdown` for the menu bar dog on every display | `island` |
| `homeCard` | string | the card on the island's Home: `note`, `usage` or `hidden` | `note`, or `hidden` where v0.17.2's `homeMemo` was off |
| `usageLook` | string | Claude usage's drawing: `walk`, `bowl`, `ink` or `surprise` | `surprise` |
| `dogPlace` | string | with the island, where the dog rests: `left` or `right` of the notch, or `menuBar`, the notch bare | `left` |
| `calendarClick` | string | `app` or `web`: what a click on the meeting opens | Calendar |
| `calendarApp`, `calendarBrowser` | string | bundle IDs for the two | Calendar, the default browser |
| `calendarAddress` | string | the web address (`https://` may be left out) | Calendar |

## Tokens

Only from the keychain: generic passwords with service `dogbar`, account `github` or `linear`. Store one with `security add-generic-password -s dogbar -a github -U -w` (`-w` last, so it prompts and the token stays out of your history). The dog reads it through `/usr/bin/security`, which made the item, so there's no access prompt; `-A` isn't needed.

- **GitHub:** a classic token (`https://github.com/settings/tokens/new?scopes=repo,read:org&description=dogbar`): `repo` for private repos, `read:org` for team requests. Fine-grained tokens need org-owner approval for org repos.
- **Linear:** a personal API key (Settings › Security & access).

## Shortcut lists

`keys.txt` in Shoji's support folder holds your shortcuts for any app: a `# Group` line, then a line per shortcut, the keys, two spaces or a tab, and what they do. The dog's Keys and Shoji's ⌘/ sheet both show it, then the dog's own keys (`DogbarKeys.panel`), the first 24 keys of your lists and how many more. Until the file exists, a starter list (Mac, Zed) from `PersonalKeys.starter`.

## Running it

- **Build:** the `Dogbar` target in `project.yml`, built with Shoji and embedded in it; code in `Sources/Dogbar`, with `Sources/Shared` compiled into both apps.
- **Start at login:** `scripts/package.sh --install` writes `~/Library/LaunchAgents/dev.dogbar.plist` (`RunAtLoad`, no `KeepAlive`, so Quit sticks) pointing into `/Applications/Shoji.app`, and restarts the dog from the new copy. A Release Shoji also starts the dog when it isn't running, and replaces one started before the installed copy (a DMG or hand update); a second copy quits at launch, so there's one dog. Remove it with `launchctl bootout gui/$(id -u)/dev.dogbar && rm ~/Library/LaunchAgents/dev.dogbar.plist`.
- **Debug:** a Debug Shoji never starts the dog on its own (only its ⌘, does). To run it by hand, see AGENTS.md › Commands, after quitting the installed one; two dogs both want ⌃⌥D.
- **Demo** (Debug, for screenshots; `docs/images/README.md`): `--demo` fills the dropdown with invented data and opens it; `--demo --island=<stage>` shows the island instead, at `ears`, `home`, `reviews`, `worktrees`, `memo`, `keys`, `ask` or `translate` (with `--translate`, which translates an invented Finnish sentence on the Mac). A demo leaves the keyboard and the global keys where they are (the installed dog's), and `--fold` folds it again after a moment.
- **Identity and signing:** `dev.dogbar`, so the old standalone dogbar's choices carry over. `package.sh` signs it with "Shoji Local", and before Shoji, whose signature seals its contents, so calendar and Finder access survive updates; ad-hoc (CI) builds ask again.
- **From a terminal:** `…/Dogbar.app/Contents/MacOS/Dogbar --once` runs the same lookups and prints the counts, chips and titles: the first thing to run when something looks wrong. It sees the terminal's calendar access, not the dog's.

## Technical notes

- **The dropdown's glass** is Control Center's: a borderless, non-activating `NSPanel` at `.popUpMenu` level, always dark appearance, white ink in three grades (`ink`), each module its own `.regular` glass with a hairline, and a blurred `Shade` behind it all instead of a frame. Glass goes behind the content as a layer (on the content it blends the content's own text into the backdrop); no `GlassEffectContainer` around it (it hoists every shape on top of the text); no `NSVisualEffectView` (it draws a flat box); the shade's blur stays inside the 20 pt margin, or the window edge clips it into a line.
- **Checking the look:** `ImageRenderer` drops everything inside a glass effect, so set `panelGlass` to `false` for offscreen layout checks; for the real look, capture the window (`screencapture -l`), or have a process capture its own windows with ScreenCaptureKit (`SCShareableContent.currentProcess`), which needs no permission.
- **The dropdown's window** overrides `canBecomeKey`, or Esc never arrives; closes on outside clicks through a global mouse monitor (no permission needed); grows downwards from under the dog, and from the hot key on another display drops in at that display's top right, as Control Center does.
- **⌃⌥D, ⌃⌥T, ⌃⌥L, ⌃⌥P and ⌃⌥M** are Carbon hot keys, the one global shortcut API needing no Accessibility permission, told apart by their `EventHotKeyID`; L is registered only while the island shows, P and M while their part is on (checked at launch, when Settings applies and at a press).
- **Noren's window** (`noren.swift`, sizes in `norenshape.swift`) is one borderless, non-activating `NSPanel` three levels above the main menu, on every Space (`canJoinAllSpaces`, `fullScreenAuxiliary`, `stationary`), with `hidesOnDeactivate` off since the dog is never active. The notch comes from the sizes of `NSScreen`'s `auxiliaryTopLeftArea` and `auxiliaryTopRightArea` (220 × 38 pt on a 14-inch MacBook Pro). SwiftUI draws on a fixed canvas centred on the notch; the window is only as large as the island (plus 20 pt of slack while open, for the spring and the glow), holds the old and the new shape while one becomes the other, and shrinks half a second later, ignoring the mouse until then so a transparent part never takes a click meant for the menus. With the dog kept in the menu bar, the resting window is the notch and its shoulders, drawn clear and ignoring the mouse. A tray taller than the display allows scrolls.
- **Noren's keyboard:** a press at rest is taken in `sendEvent`, before SwiftUI, and opens it. The panel can become key only while open; folding orders it out and back in, so that the keyboard returns to the app in front (a panel that only stops wanting the keyboard keeps it). Whether a running ask was left is the keyboard's to say: the panel's resign-key sets it, become-key clears it.
- **Noren's drawing:** the trays are `PanelView` with a tab, on the dropdown's `Store`; `Card` draws a fill for glass inside it (`onIsland`). The edge is the outline without its top, stroked behind the black with an angular gradient that a `TimelineView` turns, paused while folded.
- **Settings** is an ordinary window; an accessory app must activate for it to take the keyboard (Shoji yields to the dog before asking for it), and a small never-shown main menu gives its text fields ⌘X ⌘C ⌘V ⌘A ⌘Z and ⌘W. The memo's editing keys are passed on by the key monitor instead, since neither the dropdown nor the island activates the dog.
- **Never `cp` over a running binary:** macOS kills it with `OS_REASON_CODESIGNING`, which isn't a signing problem. `package.sh` replaces the whole app.
- **GitHub:** one GraphQL request with four aliased searches and the team's members (2 of the hour's 5,000 points). GitHub ends a review request at the first submitted review, a comment included, so `review-involves:@me` finds the PRs already reviewed, and `ReviewQueue` (`reviews.swift`) keeps those asked for and not approved, from their request events and latest reviews. `reviewDecision` can't tell, as it counts anyone's approval. If only that part fails, the open requests still show. `review-requested:@me` also matches team requests, so Me excludes `team-review-requested:<team>`; that works but isn't documented, and if it breaks, Team becomes an overlapping superset. `owner:` qualifiers OR together, so an org and a personal account can be listed side by side. GitHub never lets you request yourself, but a team request on your own PR matches `team-review-requested`, so the Me and Team searches carry `-author:@me` and your PRs show under Own alone.
- **Linear:** the key goes in `Authorization` as is, with no `Bearer`. Unread is the `notificationsUnreadCount` scalar. Snoozed can't be filtered server side, so it's counted from the latest 250 notifications: a floor. Assigned counts come from three aliased `issues` queries, filtered server side, so they're exact. A Linear outage never touches the PR counts or the collar.
- **Claude usage** (`usage.swift`, drawn in `usageart.swift`) comes from Claude Code itself, which has the login: `claude -p --safe-mode --no-session-persistence --output-format json "/usage"`, about a second and no tokens, since the CLI answers `/usage` without the model. It runs when the island opens, at most once a minute (R asks at once), never in the background. The limits are lines of text (`Current session: 30% used · … · resets Dec 30 at 2:20pm (Europe/Helsinki)`), not a documented format, so text that doesn't parse shows a note, never a number. An answer with turns in it means a CLI that sent `/usage` to the model as a prompt; the dog then stops asking until it restarts. The status line's documented `rate_limits` names only Pro, Max and Ultra plans, and comes only from a running session.
- **The card's pages** are a paging `ScrollView`, opened on its page by `defaultScrollAnchor` (y: the page's share of the way down; `scrollPosition` alone is ignored until the first scroll). A click and the dots move it through `scrollPosition`; only the user's scroll turns the page, since layout moves the content too.
- **Refresh:** every 300 s, on wake (timers don't fire asleep), and on opening if the data is over 30 s old. A fetch costs 276 of Linear's 3,000,000 complexity an hour.
- **Calendar** through EventKit, so every calendar in Calendar.app counts, Google ones included. **Privacy access** (calendar, controlling other apps) is tied to the code signature and belongs to Shoji: macOS asks on behalf of the app the dog is nested in, and tccd reads Shoji's Info.plist, so the dog's usage texts live there too, or the request is refused without a prompt. System Settings shows Shoji, and the dog's own status check sees the grant. Diagnose with `/usr/bin/log show --predicate 'process == "tccd"'` (zsh's `log` builtin shadows it).
- **Chrome profiles:** macOS guards Chrome's data from other apps, so `scripts/sync-chrome-profiles`, run once from your terminal, copies the profile names to `~/.config/dogbar/chrome-profiles`; run it again after changing profiles.

## The dog

`dogasset.swift` holds `dog.png` (not in this repo), line art of a sitting dog, as base64 at 256 px. One image serves every state: the collar is its only saturated region, so it is recoloured by saturation; the outline becomes the body colour with its darkness as opacity, dropping the source's pale halo. It can't be a template, having two colours, so the body is white or black by the menu bar's appearance. It's cropped to the drawing and sheared forward (`lean`), feet on the ground. Replacement art needs a transparent background and exactly one saturated region. To regenerate:

```bash
sips -Z 256 dog.png --out /tmp/dog256.png
printf '// Generated from dog.png. Do not edit by hand.\nlet dogPNGBase64 = "%s"\n' "$(base64 -i /tmp/dog256.png | tr -d '\n')" > Sources/Dogbar/dogasset.swift
```

Tuning lives at the top of `main.swift` (`refreshInterval`, `menuOpenMinAge`, `perQueryLimit`, `iconSize`, `collarTeam`, `collarMine`, `iconOpacity`), `panel.swift` (`groupStyle`, `listMaxRows`) and `norenshape.swift` (the island's sizes).
