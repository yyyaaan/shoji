# Dogbar

A sitting dog in the macOS menu bar, its collar telling your GitHub review queue, with Linear counts, your next meeting, worktrees, a memo and your shortcut lists in a Liquid Glass panel below it, or, on a MacBook with a notch, in Noren, an island around the notch. It ships inside Shoji.app as its own process (`Contents/Library/LoginItems/Dogbar.app`), so it keeps running when Shoji quits; its Quit quits Shoji too.

| Collar | Meaning |
|---|---|
| amber | at least one PR is waiting on you personally |
| green | nothing on you, but your team has PRs waiting |
| none (the dog's own colour) | queue is clear |
| `!` circle in place of the dog | the last fetch failed; the reason is in the panel and the tooltip |

## The panel

Click the dog or press **⌃⌥D** anywhere. Control Center style modules, top to bottom:

- **Dog tile:** the dog, the last update time, Linear's unread count and assigned work in Linear's own glyphs (in progress, todo, backlog, and snoozed only when there is some). A click opens the Linear inbox. The count is deliberately raw: the goal is an inbox at zero.
- **Me and Team tiles:** PRs waiting for your approval and for your team's. A PR stays until you or a team member approve it: a comment or Request changes doesn't take it off, a dismissed approval or a new request brings it back, a withdrawn request drops it. An outsider's approval doesn't count, and a PR nobody asked you or the team about stays out. Me holds what was asked of you by name or what you reviewed without approving, Team the rest; without a team only your own approval counts, and what one of your teams was asked stays once you review it. With a team set, another team's request shows only until its first review. Your own PRs are never in Me or Team, even when your team is asked to review them: they show once, under Own. A click shows only that group; again brings the rest back.
- **Meeting tile:** the next meeting within 24 hours (or started under 5 minutes ago), not all-day, cancelled or declined, with the time to go. A click opens Calendar, or the app or web address set in Settings.
- **PR list:** Me, Team, then Own, told apart by the chip's icon, never colour. The `Me`, `Team`, `Own` pills are filters (kept while the dog runs, reset at restart). On your own PRs the chip's fill is the review decision: green approved, red changes requested. The primary repo's name is left off its chips. Right-click a PR to ignore it or copy its link; ignored PRs (`~/.config/dogbar/ignore`, one `owner/repo#number` per line) stop counting and an `n ignored` menu restores them. Past 9 rows the list scrolls.
- **Branches:** one quiet line with what the two watched clones have checked out, `main` dimmer so a forgotten feature branch stands out, and `↑2 ↓6` against the upstream as of the clone's last fetch (the dog never fetches).
- **Worktrees:** every `<repo>/<branch>` under the worktrees folder, newest first; Linear branch names (`eng-1234-fix-late-upload`) show their issue number and a readable title. A click opens it in Zed, a Zed thread (`zed <dir>`, following Zed's `cli_default_open_behavior`) or VS Code.
- **Memo:** one note, shared with Shoji's scratchpad (⇧⌘K), shown as inline Markdown; ↩ or a click edits the raw text, Esc leaves. TextEdit opens the file.
- **Keys** (K): your shortcut lists, then the dog's own; see Shortcut lists.
- **Footer:** Chrome profiles, Shoji (Hachi's head: brings Shoji forward, starting it if needed), Keys, and `…` for Settings, refresh and quit.

Esc, a click outside, the dog again or a Space switch closes it; it updates in place while open.

## Noren, the island

On a MacBook the dog sits at the notch (noren, 暖簾, the split curtain in a shop's doorway). Settings › Dogbar › **Show as › Dropdown under the menu bar dog** puts it back in the menu bar.

- **At rest** it is two ears on the notch, black like it: the dog with its collar on the left (the `!` circle after a failed fetch), and on the right the meeting countdown, only while one shows, so the status items there are covered for nothing else. The window is exactly that large and never takes the keyboard.
- **Open** (a click on it, or ⌃⌥D with the pointer on that display) it grows into a tray 250 pt to each side of the notch and as far down as its content. Left of the notch: the dog (a click folds it) and the tabs. Right: the countdown, the last update time, Ask Hachi (the paw), Chrome profiles, Shoji (Hachi's head) and `…` for Settings, refresh and quit.
- **Tabs** hold the dropdown's modules, laid out across: **Home** (Linear, the Me, Team and Own tiles, the next meeting; a tile's click opens Reviews with that group), **Reviews** (the PR list with its filters, which start full each time the island opens, and the branch line), **Worktrees**, **Memo** and **Keys**. A part switched off in Settings leaves its tab.
- **Keys:** ← → go around the tabs; 1 2 3 open Reviews with that group alone (on Reviews they toggle the filters, as in the dropdown); ↓ on Home walks into Reviews; W, M and K open their tabs, again returns Home; A asks Hachi. ↑ ↓, ↩, ⌘C, C then a digit, F, S, R, ⌘, and Esc are the dropdown's.
- **⌃⌥T** shows the translation alone in the tray.
- **Ask Hachi, ⌃⌥L from any app** (or A, or the paw): Shoji's ⌘L field in the tray, with the same command (Settings › Shoji) and the same recent questions, run by the dog, so it works with Shoji closed. Shoji's own ⌘L opens it too, while the island shows on the display Shoji's window is on, and ⌘L there closes it again; Shoji asks the dog, which answers only when its island took the key, and opens its own field when no answer comes within a third of a second. Return asks, ⌥Return adds a line, Esc stops a running command and then folds the island; a short reply folds it by itself after two seconds, a longer one or a failure stays. A click elsewhere or a Space switch while it runs leaves it open, and an answer that stays (a longer one, or a failure) then waits there until you are back at it (a click on it, or ⌃⌥L); the tabs, ⌃⌥T and every way of closing but Esc (the dog, ⌃⌥D, ⌃⌥L, ⌘L) are off meanwhile, with a beep, since leaving the field stops the command. ⌃⌥L is the dog's only while the island shows.
- **Other displays:** the island lives on the display with the notch. While any display without one is connected, the menu bar dog stays too, with its dropdown, and ⌃⌥D opens the island only when the pointer is on the island's display. With no notch at all (lid closed, a desktop Mac) the choice changes nothing.
- Esc, a click outside, the dog again or a Space switch folds it. It shows on every Space and over full-screen apps.

Its tiles are raised black surfaces, not glass: the island continues the notch, which is hardware black, and has nothing to see through. Open, it has an aurora along its sides and lower edge, a slowly turning line of colour with a soft glow (still with Reduce Motion), so the black doesn't melt into a dark window; the colours mean nothing. The ears have none: at rest the island is the notch.

## Translate

**⌃⌥T** anywhere opens the panel with the clipboard's text translated into English in a module on top; only that shortcut shows it, and closing the panel forgets it. Again closes it; on a panel already open it adds the module. The translation is Apple's, on this Mac: the language comes from the text (NaturalLanguage) and the pair's model from System Settings › General › Language & Region › Translation Languages, so nothing leaves the Mac and a pair not downloaded says so rather than going online. English text reads "Already in English"; what a password manager marks as concealed or transient is neither shown nor translated. The original shows dimmed below, the first 5,000 characters of a longer clipboard. ⌘C (or Copy) copies the translation.

**Translate using Google** under it sends that text to Google and shows Google's translation below Apple's: the only way it leaves the Mac, and only on that click. It's the keyless endpoint Google's own widgets use (`translate.googleapis.com/translate_a/single?client=gtx`, the text in a POST body), unofficial, so a failure offers Open Google Translate instead: the page opens empty with the text on the clipboard to paste, so it stays out of the browser's history. Neither text is saved or logged.

**Keys while open:** ↑↓ move through PRs then worktrees, ↩ opens, ⌘C copies the link (the translation while one shows and no row is picked), 1 2 3 toggle the filters, W worktrees, M memo, K keys, C then a digit opens Chrome in that profile, F a new Finder window, S Shoji, R refreshes, ⌘, Settings, Esc closes.

**Quit** asks Shoji to quit (the distributed notification `fi.yan.shoji.quitAll`), so Shoji can still ask about anything running; Shoji takes the dog along only if its own quit goes through. With no Shoji running, the dog just quits.

## The countdown

From 20 minutes before a meeting a small countdown leads the dog in the menu bar: a bone filling up, paw prints walking up to it (3, 2, 1), or a ball rolling to its paws. It's in the menu bar's ink, green from 10 minutes, amber from 2 through the grace minutes, the collar's own colours. **Rotate** (the default) gives each meeting the next design by its place in the day.

## Settings

**⌘,** in the panel or in Shoji, or Settings in the footer's `…`. One window, Shoji Settings, with three tabs: **Shoji** (Hachi on finishes, notifications, Ask Hachi's command, sleeping agents, what opens .md links, the container hooks to copy; see `ShojiOptions`), **Dogbar** and **Connections** (below). Shoji's ⌘, opens Shoji, the dog's ⌘, and gear Dogbar, a "not connected" note or the calendar tile Connections, whose empty state is the first-run guide.

**Connections** tab:
- **GitHub, Linear and Calendar:** GitHub and Linear read Connected, Not connected, or Token found when the last fetch failed (with its error), the last two with the line to store a token, a link to make one, and Check Again. Calendar reads Allowed, Allow… while macOS hasn't asked, or Open System Settings after a no (macOS asks only once).
- **GitHub, Linear:** owners, team, primary repo and workspace, the setup below.

**Dogbar** tab:
- **Show:** each part on or off: GitHub review queue (tiles, list, collar), Linear, meeting and countdown, worktrees, memo, clone branches. A part switched off isn't fetched.
- **Show as:** the island at the notch (Noren, above), which a new install shows, or the dropdown under the menu bar dog.
- **Panel:** links in which browser, worktrees in which editor, the countdown design.
- **Click on the next meeting:** Calendar, another app, or a web address in a browser of its own, apart from the panel's links. Until it's filled in, or when the app is gone, Calendar opens.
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
| `worktreesFolder` | string | holds `<repo>/<branch>` worktrees (`~` allowed) | no worktrees row |
| `watchedClones` | array | clones whose branch shows, first two | no branch line |
| `showGithub` … `showBranches` | bool | the parts under Show | on |
| `browser`, `editor`, `countdown` | string | Settings › Dogbar › Panel | system, `zed`, `rotate` |
| `form` | string | `dropdown` for the menu bar dog and its panel on every display | `island` |
| `calendarClick` | string | `app` or `web`: what a click on the meeting tile opens | Calendar |
| `calendarApp`, `calendarBrowser` | string | bundle IDs for the two | Calendar, the default browser |
| `calendarAddress` | string | the web address (`https://` may be left out) | Calendar |

## Tokens

Only from the keychain: generic passwords with service `dogbar`, account `github` or `linear`. Store one with `security add-generic-password -s dogbar -a github -U -w` (`-w` last, so it prompts and the token stays out of your history). The dog reads it through `/usr/bin/security`, which made the item, so there's no access prompt; `-A` isn't needed.

- **GitHub:** a classic token (`https://github.com/settings/tokens/new?scopes=repo,read:org&description=dogbar`): `repo` for private repos, `read:org` for team requests. Fine-grained tokens need org-owner approval for org repos.
- **Linear:** a personal API key (Settings › Security & access).

## Shortcut lists

`keys.txt` in Shoji's support folder holds your shortcuts for any app: a `# Group` line, then a line per shortcut, the keys, two spaces or a tab, and what they do. The dog's Keys module and Shoji's ⌘/ sheet both show it, then the dog's own keys (`DogbarKeys.panel`), the first 24 keys of your lists and how many more. Until the file exists, a starter list (Mac, Zed) from `PersonalKeys.starter`.

## Running it

- **Build:** the `Dogbar` target in `project.yml`, built with Shoji and embedded in it; code in `Sources/Dogbar`, with `Sources/Shared` (memo, shortcut lists) compiled into both apps.
- **Start at login:** `scripts/package.sh --install` writes `~/Library/LaunchAgents/dev.dogbar.plist` (`RunAtLoad`, no `KeepAlive`, so Quit sticks) pointing into `/Applications/Shoji.app`, and restarts the dog from the new copy. A Release Shoji also starts the dog when it isn't running, and replaces one started before the installed copy (a DMG or hand update); a second copy quits at launch, so there's one dog. Remove it with `launchctl bootout gui/$(id -u)/dev.dogbar && rm ~/Library/LaunchAgents/dev.dogbar.plist`.
- **Debug:** a Debug Shoji never starts the dog on its own (only its ⌘, does). To run it by hand, see AGENTS.md › Commands, after quitting the installed one; two dogs both want ⌃⌥D. `--demo` fills it with invented data for screenshots (`docs/images/README.md`), and `--demo --translate` translates an invented Finnish sentence on the Mac. `--demo --island=<stage>` shows the island instead, whatever the setting, at `home`, `reviews`, `worktrees`, `memo`, `keys`, `translate` (with `--translate`), `ask` or `ears`; a demo island leaves the keyboard where it is.
- **Identity and signing:** `dev.dogbar`, so the old standalone dogbar's choices carry over. `package.sh` signs it with "Shoji Local" before Shoji, so calendar and Finder access survive updates; ad-hoc (CI) builds ask again.
- **From a terminal:** `…/Dogbar.app/Contents/MacOS/Dogbar --once` runs the same lookups and prints the counts, chips and titles: the first thing to run when something looks wrong. It sees the terminal's calendar access, not the dog's.

## Technical notes

- **The glass recipe** is Control Center's: a borderless, non-activating `NSPanel` at `.popUpMenu` level, always dark appearance, white ink in three grades (`ink`), each module its own `.regular` glass with a hairline, and a blurred `Shade` behind it all instead of a frame. Glass goes behind the content as a layer (on the content it blends the content's own text into the backdrop); no `GlassEffectContainer` around it (it hoists every shape on top of the text); no `NSVisualEffectView` (it draws a flat box); the shade's blur stays inside the 20 pt margin, or the window edge clips it into a line.
- **Checking the look:** `ImageRenderer` drops everything inside a glass effect, so set `panelGlass` to `false` for offscreen layout checks; for the real look, capture the window (`screencapture -l`), or have a process capture its own windows with ScreenCaptureKit (`SCShareableContent.currentProcess`), which needs no permission.
- **The panel** overrides `canBecomeKey`, or Esc never arrives; closes on outside clicks through a global mouse monitor (no permission needed); grows downwards from under the dog, and from the hot key on another display drops in at that display's top right, as Control Center does. ⌃⌥D and ⌃⌥T are Carbon hot keys, the one global shortcut API needing no Accessibility permission, told apart by their `EventHotKeyID`.
- **Noren** (`noren.swift`, sizes in `norenshape.swift`) is one borderless, non-activating `NSPanel` three levels above the main menu, on every Space (`canJoinAllSpaces`, `fullScreenAuxiliary`, `stationary`), with `hidesOnDeactivate` off since the dog is never active. The notch comes from the sizes of `NSScreen`'s `auxiliaryTopLeftArea` and `auxiliaryTopRightArea` (220 × 38 pt on a 14-inch MacBook Pro). SwiftUI draws on a fixed canvas as wide as the open island and centred on the notch; the window shows only the part the island covers (plus 20 pt of slack while open, for the spring and the edge's glow), holds the old and the new shape while one becomes the other, and shrinks half a second later; while a folded island's window is still large, it ignores the mouse, so a transparent part of it never takes a click meant for the menus. A tray taller than the display allows scrolls. The edge is the outline without its top, stroked behind the black with an angular gradient that a `TimelineView` turns, paused while folded. A press at rest is taken in `sendEvent`, before SwiftUI, and opens it. It can become key only while open; folding orders it out and back in, so that the keyboard returns to the app in front (a panel that only stops wanting the keyboard keeps it). The trays are `PanelView` with a tab, on the same `Store`; `Card` draws a fill for glass inside it (`onIsland`).
- **Settings** is an ordinary window; an accessory app must activate for it to take the keyboard (Shoji yields to the dog before asking for it), and a small never-shown main menu gives its text fields ⌘X ⌘C ⌘V ⌘A ⌘Z and ⌘W. The memo's editing keys are passed on by the panel's key monitor instead, since the panel never activates the dog.
- **Never `cp` over a running binary:** macOS kills it with `OS_REASON_CODESIGNING`, which isn't a signing problem. `package.sh` replaces the whole app.
- **GitHub:** one GraphQL request with four aliased searches and the team's members (2 of the hour's 5,000 points). GitHub ends a review request at the first submitted review, a comment included, so `review-involves:@me` finds the PRs already reviewed, and `ReviewQueue` (`reviews.swift`) keeps those asked for and not approved, from their request events and latest reviews. `reviewDecision` can't tell, as it counts anyone's approval. If only that part fails, the open requests still show. `review-requested:@me` also matches team requests, so Me excludes `team-review-requested:<team>`; that works but isn't documented, and if it breaks, Team becomes an overlapping superset. `owner:` qualifiers OR together, so an org and a personal account can be listed side by side. GitHub never lets you request yourself, but a team request on your own PR matches `team-review-requested`, so the Me and Team searches carry `-author:@me` and your PRs show under Own alone.
- **Linear:** the key goes in `Authorization` as is, with no `Bearer`. Unread is the `notificationsUnreadCount` scalar. Snoozed can't be filtered server side, so it's counted from the latest 250 notifications: a floor. Assigned counts come from three aliased `issues` queries, filtered server side, so they're exact. A Linear outage never touches the PR counts or the collar.
- **Refresh:** every 300 s, on wake (timers don't fire asleep), and on opening the panel if the data is over 30 s old. A fetch costs 276 of Linear's 3,000,000 complexity an hour.
- **Calendar** through EventKit, so every calendar in Calendar.app counts, Google ones included; access is tied to the code signature and belongs to Shoji: macOS asks on behalf of the app the dog is nested in, so the prompt and Privacy & Security › Calendars show Shoji, with Shoji's usage text.
- **Chrome profiles:** macOS guards Chrome's data from other apps, so `scripts/sync-chrome-profiles`, run once from your terminal, copies the profile names to `~/.config/dogbar/chrome-profiles`; run it again after changing profiles.

## The dog

`dogasset.swift` holds `dog.png` (not in this repo), line art of a sitting dog, as base64 at 256 px. One image serves every state: the collar is its only saturated region, so it is recoloured by saturation; the outline becomes the body colour with its darkness as opacity, dropping the source's pale halo. It can't be a template, having two colours, so the body is white or black by the menu bar's appearance. It's cropped to the drawing and sheared forward (`lean`), feet on the ground. Replacement art needs a transparent background and exactly one saturated region. To regenerate:

```bash
sips -Z 256 dog.png --out /tmp/dog256.png
printf '// Generated from dog.png. Do not edit by hand.\nlet dogPNGBase64 = "%s"\n' "$(base64 -i /tmp/dog256.png | tr -d '\n')" > Sources/Dogbar/dogasset.swift
```

Tuning lives at the top of `main.swift` (`refreshInterval`, `menuOpenMinAge`, `perQueryLimit`, `iconSize`, `collarTeam`, `collarMine`, `iconOpacity`) and `panel.swift` (`groupStyle`, `listMaxRows`).
