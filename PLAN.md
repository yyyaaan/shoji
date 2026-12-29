# PLAN.md — Shoji

The current state of Shoji: what's next, how it works and what to watch out for. History stays in git and the GitHub releases.

## Status

- **Released:** v0.16.0. v0.16.1 (saved agent names, own PRs once in the dog) is merged but not published: its Release run found no runner for the DMG job; re-run it, or let v0.17.0 carry it.
- **In progress (`noren-island`, v0.17.0):** Noren, the dog's island at a MacBook's notch, first part: the dog in the left ear, a near meeting's countdown in the right, a tray with today's modules in tabs, Translate and Ask Hachi (⌃⌥L from anywhere, and Shoji's ⌘L), an aurora along its open edge. It is what a notch display shows from this version on; the dropdown stays in Settings › Dogbar › Show as, and is what a display without a notch gets. Merging publishes it, so the checks under Now come first: nothing but pictures of it was driven while building. Threads in the island and peeks are Next.
- **Blockers:** none.

## Tasks

Priorities follow the user's wishes. Keep items one line, small enough for one PR.

### Now (the user's checks)

**Ask Hachi and Translate**
- [ ] Ask Hachi by hand: with no command set, ⌘L offers Settings…, and the command typed there works on returning; an ask opens its thing, shows the reply and closes by itself; no match stays open to be changed; Esc stops a slow one, again closes; ↑ lists recent asks; ⇧Return adds a line; a click on a pane closes it, unsent text kept
- [ ] Ask Hachi saving instead of opening: the reply shows on exit code 0; saving the front browser tab asks once to let Shoji control the browser, works after Allow, and after Don't Allow the reply says the tab couldn't be read (so far tried only from a terminal)
- [ ] ⌃⌥T on copied Finnish, Chinese and English text: the translation on top, no clipboard prompt from macOS; ⌘C copies it; ⌃⌥T again closes; ⌃⌥D afterwards shows none; Translate using Google adds Google's below; an empty clipboard and a language not downloaded each say so

**Noren** (the dog on a notch display; `docs/dogbar.md` › Noren)
- [ ] On the built-in display: the dog with its collar sits left of the notch and the menu bar dog is gone; a click on it or ⌃⌥D opens the tray, Esc, a click elsewhere, the dog again or a Space switch folds it, and the keyboard is back in the app you were in; the menus and status items beside the ears still take clicks; it shows over a full-screen app; folding doesn't flicker; the open tray has its aurora edge, drifting, still with Reduce Motion, and the ears have none
- [ ] Tabs and keys: ← → go around the tabs; 1 2 3 open Reviews with that group, ↓ from Home walks into it, ↩ opens a row; W, M and K open their tabs and again return Home; the memo edits (⌘V pastes) and Esc leaves it; C then a digit opens Chrome; a part switched off leaves its tab
- [ ] ⌃⌥T in the island shows only the translation, ⌘C copies it; ⌃⌥L (or A, or the paw) asks Hachi: the reply lands under the field and a short one folds the island by itself, Esc stops a slow one, ↑ lists the same recent asks as Shoji's ⌘L; a click into another app or a Space switch while it runs (or ⌘Tab) leaves the island open, a longer answer waits there, and ⌃⌥L or a click on it brings the keyboard back; an ask that controls another app may ask for that once more, as the dog runs it
- [ ] ⌘L in Shoji on the notch display opens the island's field, and the keyboard is back in the pane you were in when it folds; ⌘L again closes it, but only beeps while a command works; with Shoji on a display without a notch, the dog quit, or Dropdown chosen, ⌘L is Shoji's own field as before; a command that controls another app asks for that once, now naming Dogbar
- [ ] VoiceOver and Full Keyboard Access reach the island's dog, tabs and buttons (a System Events script found its window but listed no buttons in it)
- [ ] A near meeting: the countdown shows right of the notch from 20 minutes before, and over nothing you need there
- [ ] With an external display: the menu bar dog and its dropdown are back for it, ⌃⌥D opens whichever belongs to the display the pointer is on; unplugging returns to the island alone; with the lid closed the dropdown is all there is. Back on Dropdown in Settings, everything is as before and ⌃⌥L is no longer taken

**Dogbar and Settings**
- [ ] Meeting tile (Settings › Dogbar › Click on the next meeting): a web address opens in the browser picked there, whatever Open links in says; another app opens; nothing filled in opens Calendar
- [ ] Review queue: a comment-only review or Request changes leaves a PR in Me with the amber collar; your approval or a teammate's takes it off
- [ ] Your own PR with your team asked to review: listed once, under Own, and not counted in Team or by the green collar
- [ ] The installed dog: one dog, its editor, browser and countdown choices kept; back after a logout; Shoji's ⌘Q leaves it; its … › Quit quits Shoji (asking when busy) and then itself, and keeps both when that's cancelled, after which Shoji's ⌘Q still leaves the dog; calendar asks once and the countdown shows after that answer
- [ ] A release DMG: Open Anyway on Shoji lets the nested dog start (its calendar prompt comes from Shoji); updating while an older dog runs replaces it at Shoji's next launch
- [ ] Footer: Hachi's head on the Shoji button is crisp and sized like its neighbours, in light and dark
- [ ] Settings tabs: a "not connected" note or the calendar tile opens Connections, the dog's ⌘, and gear Dogbar, Shoji's ⌘, Shoji, also from a full-screen Shoji, with the dog running and with none; each tab fits the window
- [ ] Connections with your real keychain: GitHub and Linear read Connected, a wrong token Token found with the fetch's error; a part switched off leaves the panel and its keys (M, W); Choose… fills a folder; ⌘V pastes in the fields, and typing there with the panel open stays text; the full panel shows PRs, Linear, worktrees and branches
- [ ] Notifications after a no: allow Shoji in System Settings, click back into Settings, and the toggle returns (Shoji running, not brought forward)
- [ ] Memo: the old scratchpad and dogbar memo are both in `memo.md` (a note that seems missing is in `scratchpad.txt`); an edit in the dog's Memo shows in an open ⇧⌘K window, and one in ⇧⌘K the next time the dog opens; the panel's memo takes ⌘V ⌘A ⌘C ⌘X ⌘Z (M, then ↩)
- [ ] ⌘/ shows your lists and the dog's keys on the right, and fits a Split View tile and the smallest display in use; Edit your lists (or Settings › Dogbar › Your shortcuts) opens `keys.txt`, and an edit shows in the sheet's next opening and the dog's K

**Agents and threads**
- [ ] `cd ~/x; claude` on one line: the card's folder changes as Claude starts, not when it quits
- [ ] Codex after a quit and reopen comes back with `codex resume`, also through an alias (`alias cx=codex`)
- [ ] Sleeping agents without the wait: with Shoji quit, set an agent thread's `lastActive` in `threads.json` to `python3 -c 'import time; print(time.time() - 978307200 - 3 * 86400 - 3600)'`; reopened, its resume waits at the prompt, survives a `git pull`, and Return wakes it. With `+ 600` instead of `- 3600` and the thread unfocused, its running agent stops within 25 minutes. Settings › Shoji › Agents takes days typed or by the arrows, applied two seconds later or on leaving the window; 0 is never, and an old off carried over as 0
- [ ] Saved names: an agent card named by Claude (its topic, or `/rename`) keeps that name after Shoji's quit and reopen before the resume has printed, after ⇧⌘T, and asleep (the `lastActive` line above); a new topic replaces it, your rename wins, `/clear` and quitting the agent return it to the folder
- [ ] Restart in your own pane (after `exit`) takes the keyboard without a click; a dead shell's card loses its count badge; a Hub card's branch follows a `git switch` in its thread
- [ ] ⌘Q's busy list; a screenshot dragged from Finder onto Claude Code

**Shelf, panes and Hub**
- [ ] Card groups: Moon / Mountain in a card's menu (shelf and Hub) mark it; ⌘1–9 skip marked cards and ⌥⌘1–9 reach the moon ones; holding ⌘ or ⌥⌘ badges both ("1", "⌥1"), mountain cards none; ⌥⌘ with a number past the last moon card beeps and types nothing into an agent; ⌃⌘1–4 arrange the panes
- [ ] Cards: the hover peek on full cards; mini cards glowing orange or ivory while Hachi wants them; on busy cards, cut-off text rolling now and then, out of step, and none with Reduce Motion
- [ ] Empty pane in real use: compact rows, maximized, after ⌘K closes and after a relaunch
- [ ] Hub cards on real threads: the last lines skip Claude Code's and Codex's input box, footer and spinner, and the reply shows (else tune `Excerpt`)

**Floating windows**
- [ ] ⌘K and ⇧⌘K windows: glass header, solid body, rounded corners, shadow, no window buttons; drag by the header, resize from the edges, open fresh at the default place; clicking a pane leaves them open and typing goes to the pane; ⌘K / ⇧⌘K bring them back, then close them; in Split View (compact, a full-screen tile) they open, move and resize inside the tile and close cleanly
- [ ] ⌘W closes the floating window at the keyboard, else the thread; held, it closes only that one (a thread's empty pane stays until a second press)
- [ ] Esc closes the quick terminal at an idle prompt, but reaches vim, fzf's ⌃R, less and Claude Code while they run; Esc during Japanese input cancels the composition only; the Hub's Esc still works with the windows open but not at the keyboard
- [ ] Scratchpad: smart quotes and dashes stay off, undo works, the text survives a quit, ⌘+ / ⌘− size it
- [ ] .md links (Settings › Shoji › Open .md links in; an old mdv choice carried over): ⌘-click a `./x.md`, `~/x.md` or absolute .md path in a pane; each of Default app, Edge and mdv opens the right file, a relative path from the thread's folder. In mdv a short file stays until q or Esc; a long one pages and quitting the pager closes the window; images show; ⌘-clicking one from an open quick terminal swaps it for the reader, which has the keyboard

**Sweeps**
- [ ] Accessibility: Interface Size 85–130% at widths near 740 and 1360, compact and ⌘K at 480 pt; VoiceOver, Full Keyboard Access, Increase Contrast, Reduce Transparency, Reduce Motion
- [ ] The terminal checklist below, at the next SwiftTerm bump

### Next
The user's wishes, recorded as they come.
- [ ] Ask Hachi: example asks as hints in the empty field, from the user's own command or a setting, never built in (the repo is public)
- [ ] Retake `docs/images/shoji.png` and `dogbar.png` (`docs/images/README.md`): the dog's footer now has Hachi's head

**Noren, the island** (accepted 2026-12-29; what is built is in `docs/dogbar.md` › Noren). Settled for what follows: no Approve or Deny in it, go-to only, until Allow once is decided with the Hub; peeks replace Shoji's notifications only while the island shows; hover opens it only as a setting, off at first; nothing can be dropped on it yet; a display without a notch keeps the dropdown (a pill under the menu bar later, if wished).
- [ ] Thread feed: Shoji tells the dog its threads' names and statuses on every change, the dog sends back a go-to; the right ear (a meeting within 2 minutes, else needs you, else the countdown, else unseen finishes, else working), a Threads tile and tab. Status is still set only in `ThreadStore`. A file in the support folder rather than a distributed notification, which would show names and agents' questions to any local process; written per status change, never per tool step, and the dog checks that Shoji runs before trusting it
- [ ] Peeks and edge light: one line under the notch for about four seconds (needs you, finished, meeting in 2 minutes, review asked, a Hachi reply that came after the island folded), never taking the keyboard, each with its switch; held back while a calendar meeting runs; static with Reduce Motion
- [ ] Hover after a short dwell opens the tray: a setting, off at first
- [ ] `docs/images/noren.png` and a line in the README (`--demo --island=home`)

### Later
- [ ] Hub: a running command's listening ports (libproc on the shell's children) with Open in Browser
- [ ] mdv: Read… in a card's menu (a .md picker in the thread's folder). Not on drop: a file dropped on a pane must still paste its path for agents
- [ ] mdv: a docs pill on a card listing the thread folder's PLAN.md, README and docs/handoffs/*
- [ ] mdv (asks for its author): accept SwiftTerm's XTVERSION reply in `hasPlaceholders` (term.go) so images work without the flag; a watch mode that re-renders on change

### Parked
Only when the user asks.
- [ ] "Allow once" from the Hub: only when the prompt is visible on the card, sending exactly the shown keystroke
- [ ] Agents without a terminal: status over a network listener (a localhost TCP listener with a per-launch token, or a mounted socket). The container hooks likely work over SSH to Linux too; untested
- [ ] opencode status and resume: no Claude-style hooks; likely a small JS plugin through `OPENCODE_CONFIG_DIR` forwarding to `shoji-hook`

## Product

A calm command center for the terminals the user already runs all day. Claude Code and Codex stay plain CLIs on their subscriptions; Shoji organizes them, shows what each needs, and gets the user there in one step. Not an editor, diff viewer, file browser or agent client. Dogbar, the menu bar dog, is described in `docs/dogbar.md`.

### Rules
- **Threads are shells:** the card reflects whatever runs; bars and marks have no fixed meaning.
- **Other panes never change behind your back:** a click fills an empty pane or replaces yours; splits, drops and the pane dropdown give exact control.
- **You stop processes yourself:** ⌃C, or Close Thread (which asks); Restart only for a shell that has ended. The one exception: an agent unused for 3 days (a setting) is put to sleep.
- **Quiet chrome:** glass on surfaces, never on small controls; pane controls on hover; the lantern, stones and bamboo are the only custom glyphs, the bonsai only where no status is.
- **Menus hold actions and what you switch often; set-once options live in Settings** (⌘,), the one settings window, which the dog's process shows (tabs Shoji, Dogbar and Connections) and which writes Shoji's options to Shoji's defaults, posting each change so a running Shoji applies it at once.
- **Git branch from `.git/HEAD`,** never a `git` process in Shoji.
- **Nothing of the user's in code or docs** (accounts, orgs, workspaces, folders): the repo is public; Dogbar's setup is settings with no defaults.
- **Self-signed, not notarized;** merging a `MARKETING_VERSION` bump publishes `vX.Y.Z` with its DMG.
- **Names:** Hachi no Shoji (ハチの障子), Shoji for short; `fi.yan.shoji`, Debug `fi.yan.shoji.debug` (Shoji Debug); the dog `dev.dogbar`, Debug `dev.dogbar.debug`.

### The window
- **One window, two forms, by width** (the Split View divider sets it): full above 720 pt, compact below 680, unchanged in between so a drag doesn't flicker; the window goes down to 480 pt (about 60 columns). Each form has its own panes.
- **Full form:** no title bar; the shelf shares the top row with the window buttons, Hachi's corner below them (empty until something needs you; a click opens it), and at the top right the lantern (Hub), the stones (a new thread in a folder) and the bamboo (⌘K). Panes fill the rest.
- **Compact form** (made for Split View beside a full-screen editor or browser): no shelf; a slim strip with Hachi beside the window buttons; one column of one or two rows. Each time the window narrows it starts from the full layout's right edge: the bottom two panes of its right-hand column, else its last two panes (not saved). ⇧⌘D adds a second row; ⌘D and ⌃⌘2–4 are off.
- **Room light:** panes are `Palette.paneOpacity` (80%) opaque, never blurred, so the backdrop tints them, cool on the left and warm on the right; text, caret, selections and coloured cells stay opaque. The quick terminal stays solid, and Reduce Transparency makes every pane solid.

### Shelf and cards
- Glass cards in the user's order, split into groups by plain bars (no titles, no fixed meaning); scrolls sideways when full. Drag a card onto another to place it before or after (by half); the card menu also has Move Left / Right and Add / Remove Bar Before.
- Card: status icon, a tag for what runs (CLAUDE / CODEX / the command's name), name, subtitle, elapsed time. Hovering a moment shows the whole name and subtitle under it, plus the folder when the subtitle is something else. While working or running, a subtitle that doesn't fit (a mini card's name) slides to its end and back about every 30 s, cards out of step; never with Reduce Motion.
- **Name:** your rename, else an agent's topic (its terminal title, unless that only names the agent or repeats its command line; saved with its session, so a sleeping, relaunched or reopened card keeps it until the session ends or another starts), else the folder's name, numbered ("shoji 2") only when two threads would read the same, the newer one getting the number. **Subtitle:** the folder; a plain command's command line; an agent's question while it needs you.
- **Mini card** (card menu › Mini Card, full form): 44 pt wide, the status icon (none while idle) over the name in the subtitle's style, reading top to bottom; count badge (9+ above nine), drops and the ⌘ badge work as on a full card. With no room for Hachi, it glows instead while he wants it: orange, or ivory for an unseen finish.
- **Marks** (the user's card groups): the card menu's Moon or Mountain puts a card in one of two groups besides the default, wherever it sits; bars don't change it. Full and Hub cards show the mark's symbol at the end of the name, ivory like the subtitle; mini cards don't.
- Needs-you card: orange border and glow, count badge, Hachi. A turn that finishes unseen keeps its tick with ivory chrome and a soft halo; Settings › Shoji › Show Hachi when an agent finishes also brings Hachi, the corner and ⌘J.

### Panes
- A split tree: split right, left, down or up from the header's Split menu, its right-click menu, ⌘D / ⇧⌘D, or a card dropped on a pane's edge (the half it takes is previewed, only where that split is allowed); the middle of a pane swaps. A new split shows your most recent thread that isn't on screen, else a new shell in that folder. Drag a gap to resize, double-click it to even. Splits that would leave a pane under 320×160 are refused. Panes › ⌃⌘1–4 snaps to one, two columns, three (one tall left) or a grid, keeping your pane and filling from recent threads.
- **Going to a thread** (card click, ⌘1–9 or ⌥⌘1–9, ⌃Tab, ⌘J, Hachi, a notification): on screen, it takes focus and glows ivory briefly; otherwise it fills an empty pane (yours first), else opens in your pane (with none focused, the least recently used one that isn't waiting for you). Any go-to ends a maximize. ⌥-click or Show in This Pane brings it to your pane; dropping a card, or a pane's dropdown, puts it in that pane, trading places if it's on screen.
- **Pane header:** status, name, folder; on hover or keyboard focus, a chevron (the thread dropdown: the shelf's cards, then New Thread), Split and Maximize, whose space is kept so the name never moves. Double-click maximizes; Restart once the shell has ended. In the compact form the name itself is the dropdown.
- Close Pane keeps the thread on the shelf. ⌘W closes the thread (asking while something runs) and leaves its pane **empty**: a picker of the threads not on screen, New Thread and Close Pane, by ↑ ↓ and Return or a click; a go-to or a dropped card fills it too, and ⌘W there closes the pane. The last pane always stays. Empty panes are saved with the layout; the other form just loses the closed thread's pane.
- ⇧⌘T reopens this session's latest close, newest first: a pane or thread returns to its spot (the same tree if nothing changed, else the pane it left empty, else beside its old neighbour), a thread to its card place too, relaunched like after a quit, its agent resumed and a command left at the prompt; its scrollback is gone. Closing an empty pane isn't reopened.
- Files or text dropped on a pane paste into its terminal (files as escaped paths, like Terminal).

### Getting around
- ⌘1–9 go to the first nine unmarked cards, ⌥⌘1–9 to the first nine moon cards; mountain cards have no keys. Holding ⌘ (or ⌥⌘) alone badges every card that has one ("1", "⌥1") until any key or leaving Shoji. A number with no card beeps and never reaches the terminal.
- **Stones** (under the lantern): a menu of the folders inside one you choose (home at first; hidden folders and app bundles left out). Picking one opens a new thread there, after your card.
- ⌃Tab / ⌃⇧Tab: recent threads like ⌘Tab; a tap returns to the previous one, holding ⌃ shows the list, Esc cancels.
- ⌘K or the bamboo: a quick terminal in the focused thread's folder, in its own **floating window** above Shoji's (not other apps'): dragged by its header, resized from its edges, no window buttons, fresh at the default place every time. It stays while you work in the panes beneath. ⌘K brings it back to the keyboard, and from there closes it, as do ⌘W, `exit`, a click on the lit bamboo, and Esc while nothing runs under its shell. A command still running when it closes becomes a thread beside the focused card.
- ⇧⌘K: the **scratchpad**, one plain-text note (no smart quotes or dashes) in the same kind of window. Esc, ⌘W or ⇧⌘K from it closes it. Saved half a second after typing stops, on close and on quit, to `memo.md`, the dog's Memo too; Shoji takes the dog's edits unless it has unsaved typing of its own.
- ⌘L: **Ask Hachi**, a Spotlight-like glass field. Return runs the one command set in Settings › Shoji (none built in; until then the field offers Settings…) with the text as its last argument, and shows what it prints. Exit code 0 is done: a one-line reply (up to 160 characters) closes by itself after two seconds, a longer one stays. 3 is nothing found, any other a failure; both stay open with the text to change. Esc stops a running command, which also ends after 1 minute; otherwise Esc, ⌘L, ⌘W or a click elsewhere in Shoji closes the box, keeping unsent text. A click elsewhere never stops a command; ⌘L returns to it. ↑ in an empty field lists recent questions. Shoji itself opens nothing and talks to no model. While the dog's island shows on the window's display, ⌘L opens the field there instead (the same command and recent questions, also on ⌃⌥L from any app; `docs/dogbar.md` › Noren), so there is one Ask Hachi to look at; Shoji's own field is for a display without a notch, the dropdown, or no dog.
- **Open .md links in** (Settings › Shoji): the Mac's default app (the default), any installed app that opens .md, or `mdv` when the login shell finds it at launch; one since gone means the default app. It applies to a ⌘-clicked `.md` path in a terminal (SwiftTerm only links paths starting with `/`, `~/`, `./` or `../`), relative ones resolved from the thread's folder. mdv reads in the quick terminal's window, taking an open one's place (if it's running something, that becomes a thread): a short file stays until q or Esc, a long one pages in your pager (`$MDV_PAGER`, `$PAGER`, else less) and quitting it closes the window.
- Menus: **Threads** (cards, ⌘J, ⌃Tab, Open in VS Code ⌥⇧⌘E / Zed ⇧⌘E), **Panes** (focus, split, close, maximize, layouts), **View** (Hub, Interface Size, text sizes). No submenus; titles come from the `Shortcut` catalog, which also feeds the ⌘/ sheet.
- **Sizes:** ⌘+ / ⌘− / ⌘0 step the terminal text (50–200%); View › Interface Size scales the chrome (85–130%); ⌥⌘+ / ⌥⌘− / ⌥⌘0 keep one thread levels apart from the rest.
- **Reaching you:** Hachi's corner and count, the Dock badge, and macOS notifications while Shoji's window is out of sight (another Space, minimized or covered; a setting turns them off). All count the same threads.
- **Sleeping agents** (Settings › Shoji: days, 3 unless changed, 0 never): an agent thread with a session to resume and no typing, focus or hook for that long is relaunched like after a quit, its resume waiting at the prompt for Return; scrollback goes, the resume reprints the chat. Status doesn't matter (an Esc-interrupted Claude stays Working). It sleeps on through relaunches and other commands until its resume runs or an agent turn starts. Checked at launch, before any thread starts, then every 15 minutes.
- ⌘Q asks only when something is busy (working, needs you, running a command, or the quick terminal running one), naming it.

### Hub
- ⇧⌘H or the lantern at the top right (brighter while the Hub shows), full form only (narrowing the window leaves it). It covers the panes, which stay hosted underneath with no terminal holding the keyboard; Esc, a card click or any go-to returns to Threads. ⌘W is off there, since the focused thread is out of sight.
- Top row: Hachi, the thread count, and pills for needs you (a click is ⌘J), finished unseen, working, running and failed; when they don't fit, the pills wrap onto rows below and the corner column stays put. With no pill to show, a bonsai and "All quiet".
- Small cards (from 320 pt), all one height, in shelf order: each group is a column read top to bottom, with a full-height bar between groups. Spare columns go to the tallest group, as many as it takes to lose a row; with more groups than fit, the Hub also scrolls sideways. Each card: status, name and status pill (none while idle); tag, folder and git branch, elapsed time; one line from hooks or the shell (none while idle); the last 2 lines of its screen (4 when idle), skipping an agent's input box and footer; a last row with Open Maximized, Restart once the shell has ended and Hachi when it wants you, then Finder, VS Code and Zed. A click opens the thread; right-click is the card menu.
- Screen lines refresh once a second, only while the Hub shows and for cards in view. Visual reference: `docs/design/hub.html`.

## Architecture

```
┌──────────────────────── Shoji.app (SwiftUI) ────────────────────────┐
│  UI: shelf · panes · Hachi                                          │
│        ▲ observes                                                   │
│  ThreadStore (@MainActor @Observable) ◄── StatusEvent ──┐           │
│        │ saves                                          │           │
│  threads.json                                           │           │
│  Terminal/SwiftTerm ── title, bell, exit, shell reports ┤           │
│  Status/HookServer ◄── shoji-hook ◄── CLI hooks ────────┘           │
└─────────────────────────────────────────────────────────────────────┘
```

Files live in `~/Library/Application Support/Shoji` (`Shoji-Debug` for Debug builds): `threads.json`, saved half a second after a change and on quit, `memo.md` (the scratchpad and the dog's Memo, likewise), `keys.txt` (the user's shortcut lists, once edited) and `hook.sock`. `SharedFiles` (`Sources/Shared`, compiled into both apps) names the shared ones. A `threads.json` Shoji can't read (corrupt or newer) is renamed `threads.unreadable-<time>.json` (a UUID when that name is taken), never overwritten.

### `threads.json`

```json
{
  "schemaVersion": 1,
  "threads": [
    { "id": "6F1C…", "title": "auth-refactor", "folder": "~/code/app", "group": 0, "order": 0,
      "command": "claude", "resumeId": "abc123…", "resumeAgent": "claude", "topic": "Fix login flow", "textSteps": -1, "isMini": true, "mark": "moon",
      "lastActive": 787654321.5, "isAsleep": true }
  ],
  "layout": { "root": { "pane": { "id": "6F1C…" } }, "mode": "single", "openThreadIds": ["6F1C…"] }
}
```

- `title`, `textSteps`, `isMini` and `mark` (`moon` or `mountain`) are optional; `folder` follows the shell; `group` / `order` place the card. The array is in creation order, which decides who gets the number among same-named threads; a reopened thread counts as the newest.
- `command` is what ran at the last save and `resumeId` its agent session, `resumeAgent` naming the CLI: a relaunch runs `claude --resume <id>` or `codex resume <id>` at the first prompt (only types it there while `isAsleep`), or leaves `command` at the prompt for Return. `topic` is that session's last topic, following the agent's title only when its topic changes (a resumed agent names itself first), written only with a `resumeId` and never while asleep (whatever runs then isn't the saved session); a new session id takes the running agent's topic, so no session inherits another's (a resume keeps its id; one made with `--fork-session` loses the name until the agent titles itself). `lastActive` (seconds since 2001, 10-minute steps) is the last use.
- `layout.root` is the split tree, panes named by their thread's id; an id that is no thread's is an empty pane. `mode` and `openThreadIds` are written for older Shoji and read when `root` is missing. Unknown keys are ignored.
- Runtime only: status, activity, agent, terminal views, which form is showing and the compact form's panes, the Hub, what ⇧⌘T can reopen.

### Status

| State | Source |
|---|---|
| Idle | at the prompt (launched, or a command ended with 0 / 130); Claude at its own prompt; Done or a failed command once focused |
| Running | a command other than claude / codex (zsh `preexec`) |
| Working | Claude or Codex `UserPromptSubmit` / `PostToolUse` (which also names the tool for the Hub); typing into a needs-you thread |
| Needs you | Claude `Notification` (not `idle_prompt`); Codex `PermissionRequest`; bell while working |
| Done | Claude or Codex `Stop`; Codex `Interrupt`. Unseen when it lands outside the focused pane or while Shoji is in the background; under the Hub the focused thread still counts as seen |
| Exited(code) | a command failed (clears on focus), or the shell ended (Restart) |

Shell reports from the zsh integration: `cwd;<path>` each prompt and each `cd`, `cmd;<line>` before a command, `done;<code>` after it. Hook transport: `shoji-hook` opens one connection per event to `hook.sock`, the thread id on the first line (then ` claude` or ` codex` from `SHOJI_AGENT`), then the CLI's JSON. In a container (`ContainerHooks`, copied from Settings › Shoji) the hook writes `hook;<agent>;<base64 JSON>` as a shell report to its agent's terminal instead; the thread is whichever terminal it lands in, the agent comes from the report, and the session id is dropped so nothing resumes on the Mac.

## Gotchas

- **Login shell must be interactive too** (`$SHELL -l -i -c 'exec …'`), or PATH from `.zshrc` (nvm, where `codex` lives) is missing.
- **zsh integration hooks in on the first prompt**, after `.zshrc`, with its precmd first so `$?` is the command's; a `.zshrc` that resets `precmd_functions` disables it. Typed `claude` / `codex` get hooks through its functions (aliases work); scripts calling the binary directly get none. The loader unsets `SHOJI_ZSH` and gives `ZDOTDIR` back, so a nested zsh doesn't report twice; the cost is that `exec zsh` leaves the thread without folder, command or agent status until Restart.
- **Claude `Notification` with `idle_prompt`** fires about 60 s after a finished turn; it's ignored so Done doesn't turn into Needs you.
- **No hook fires between approving a permission and the tool finishing**, so typing into a needs-you thread counts as the answer (→ Working).
- **Resume ids come from `UserPromptSubmit` / `PostToolUse`**, not `SessionStart`, which also fires for sessions that can't be resumed.
- **Codex hooks need the user's trust once** in `/hooks` (keyed by their hash; Debug and installed builds separately). Keep `CodexHooks` stable, never pass `--dangerously-bypass-hook-trust`; `codex debug prompt-input -c '…'` checks an override without a model call. `Stop` / `Interrupt` expect JSON when a hook prints; `shoji-hook` prints nothing.
- **Darwin `accept()` inherits `O_NONBLOCK`** from the listener; `HookServer` clears it. It reads one connection at a time, so a client that never closes holds the others for its 1 s timeout.
- **Hooks name their CLI only through the zsh functions** (`SHOJI_AGENT`); without it the agent comes from the command line, else Claude is assumed.
- **Terminal replies arrive as input:** SwiftTerm sends its answers to an agent's queries down the same path as keys, so only input to the focused pane, Shoji in front, counts as use. `lastActive` moves in 10-minute steps so typing doesn't rewrite `threads.json` or redraw cards.
- **Key equivalents repeat while held:** ⌘W drops its repeats until the key comes up (`FloatingPanel.swallowRepeats`), or a held ⌘W goes on closing.
- **Hook socket paths are capped at 104 characters.** A support folder under a long path (a scratchpad, a demo home) silently leaves Shoji without hooks.
- **A restarted terminal's old process still reports its exit**; `TerminalSessions` ignores events from a backend that's no longer the thread's.
- **Focus requests must settle.** `SwiftTermBackend.focus()` reports `.focused` itself when the view already has focus; `TerminalHost` acts only when a request arrives, so a stale one can't pull typing back; clicks focus in `ShojiTerminalView.mouseDown`. A restarted terminal is a new view and the old one takes first responder with it, so `TerminalSessions.restart` asks again (`ThreadStore.refocus`).
- **Terminals keep their size and their host.** Never size one to zero (TUIs redraw badly); `TerminalContainer` keeps the last real size. `PaneGrid` places one `PaneView` per thread by frame, at the same place in both forms, so layout changes don't re-host terminals.
- **A translucent terminal stacks with whatever is behind it.** SwiftTerm paints its own background at `backgroundOpacity`, so `PaneView` fills only the margin around it (an even-odd `Margin`). Never set the terminal's background to 0 and let SwiftUI draw it: the IME overlay and whole-screen reverse video use that colour.
- **The Hub hides the panes, it doesn't remove them.** `PaneGrid` stays at opacity 0 underneath so terminals keep their host and size, and `MainView` takes first responder from the terminal. `focusRequest` and `showsHub` clear each other: asking for a pane's focus leaves the Hub, closing a thread from it doesn't. Esc is a key equivalent there, off while a floating window has the keyboard.
- **The Hub's lines come from the live screen:** `terminalContentSnapshot(region: .history(maximumScrollbackRows: -1))`, whatever the user scrolled to (`visibleRowsText` and `getLine(row:)` follow the scroll). Display only; `Excerpt` cuts at the first box-drawing rule in the last 12 non-blank rows (an agent's input box).
- **The card peek is an overlay, not a popover:** a transient popover swallows the click that closes it, so the card would need two clicks. `ThreadCard` raises a `CardPeek` anchor preference and `MainView` draws it, not hit-testable.
- **Hooks run without a controlling terminal** (Claude Code detaches them), so `/dev/tty` fails. `ContainerHooks` walks `/proc` up from `$PPID` to the first process whose stdout is a `/dev/pts/*` and writes there; with no `/proc` (the Mac) it does nothing. Payloads over 128 KB of base64 (a long reply, a big tool result) are skipped. Anything printed in a thread can fake its status this way, as with the zsh reports: status only, never typing.
- **Cards are one flat `ForEach` keyed by thread**, on the shelf (a bar drawn beside the card after it) and in the Hub (the `HubColumns` layout). Nesting them per group re-creates a card whenever its group's identity changes, losing its state and screen lines. `HubColumns` isn't lazy (bars need the tallest column), so `HubCard` snapshots only while `onScrollVisibilityChange` says it's in view.
- **Inside a `GlassEffectContainer`, overlays added after `.glassEffect` draw under the glass.** Put borders and badges first.
- **Hidden title bar:** content ignores the top safe area; the leading 78 pt stays clear for the window buttons; the window drags by its background.
- **⌃Tab is a local key monitor** (`RecentSwitchKeys`), since the switcher needs ⌃'s release and the keys must not reach the terminal; it stands down while a sheet or alert is up. The card numbers (`CardNumberKeys`) watch the same events and consume only a ⌘ or ⌥⌘ number with no card (outside panels, sheets and alerts), so it can't reach the terminal; ⌘Tab's Tab never reaches the app, so the numbers can show under the app switcher until Shoji goes inactive.
- **Ask Hachi's command** runs as `/bin/zsh -l -c '<command> "$1"'`, the question being `$1` and never part of the shell's text, with `~/.local/bin` and Homebrew added to the app's bare PATH. Stopping signals the whole process group, since a script's children outlive it; what ignores that is killed after five seconds. Its output goes to files: a pipe stays open as long as anything the command started holds it. Shoji and the dog both run it (`Sources/Shared/AskHachi.swift`), each from its own process, so what the command may control is granted to each.
- **A terminal draws only in a window macOS calls visible** (`occlusionState`), so a test window behind others shows it blank.
- **Floating windows** (`FloatingPanel`) are `NSPanel`s that can't become main, so `NSApp.mainWindow` is always Shoji's and menus act on it. Each panel's key state is kept (`Popup.isKey`, `Scratchpad.isKey`, `AskHachi.isKey`), because ⌘K, ⇧⌘K, ⌘L, ⌘W and the Hub's Esc depend on which window has the keyboard. NSPanel closes on Esc by itself, so `cancelOperation` is a no-op and `sendEvent` hands every key-down to Shoji first, except while an input method composes. A key that closes a window has its repeats dropped until it comes up, or a held Esc would reach the pane next in line (Claude Code's interrupt). Closing the quick terminal refocuses a pane only if it had the keyboard; `SwiftTermBackend.focus()` makes its window key, so a go-to takes the keyboard back to the panes.
- **Esc closes the quick terminal only when its shell has no child processes** (`proc_listchildpids`), which covers fzf's ⌃R widget, vim and agents even without the zsh integration. A shell with a background job or a prompt daemon (gitstatusd) never closes on Esc.
- **mdv only pages long files.** A short one prints and exits at once, so a reader closes on exit only after a key reached it (quitting the pager), else it stays until q or Esc. A key typed while the login shell is still starting counts too, so such a short file closes as soon as it prints.
- **⌘W is Close Thread, or Close Pane on an empty pane:** `ShojiCommands` replaces `.saveItem`, which also removes Close Window. `focusedPaneId` may be an empty pane; `focusedThreadId` is only ever a thread.
- **`NSApp` is nil during `ShojiApp.init`.** `Notifier` waits for `didFinishLaunchingNotification`; tests never build it, so launch the Debug app after changing launch wiring.
- **Debug notifications** ask once as "Shoji Debug" and post nothing while its window is in sight. `scripts/shoji-hook` with `SHOJI_THREAD_ID` and `SHOJI_SOCKET` raises needs-you without an agent.
- **A Debug Shoji never starts the dog on its own** (`DogbarHelper`; only its ⌘, does), so it can't add a second one beside the installed dog; two dogs both want ⌃⌥D. A dog that finds another copy of itself running quits at launch (login and Shoji can both start it).
- **The scratchpad watches its folder, not `memo.md`:** atomic saves replace the file (a new inode), which a watch on the file itself would lose. Every write in the support folder (`threads.json` too) rereads the memo, which is small.
- **macOS asks for the dog's privacy access on Shoji's behalf** (the app it is nested in): tccd reads Shoji's Info.plist, so the dog's usage texts live in Shoji's too, or the request is refused without a prompt. The grant is Shoji's (System Settings shows Shoji) and the dog's own status check sees it. Diagnose with `/usr/bin/log show --predicate 'process == "tccd"'` (zsh's `log` builtin shadows it).
- **Settings writes another app's defaults:** the dog writes Shoji's options with `UserDefaults(suiteName:)` (Shoji's ID from the enclosing bundle, so Debug pairs with Debug) and sends the values in the distributed notification, since one process's defaults can lag another's write; it calls `CFPreferencesAppSynchronize` before reading.
- **Installed apps come from Launch Services by path:** it also lists test browsers in caches and apps inside other apps, and Safari lives under `/System/Volumes/Preboot`, so `InstalledApp` filters by folder.
- **Sign the dog before Shoji:** `package.sh` signs `Contents/Library/LoginItems/Dogbar.app` first, since signing Shoji seals its contents.
- **One Debug Shoji at a time:** a second instance takes over `hook.sock`, and both write `threads.json`.
- **A blank icon in ⌘Tab or the Dock is a stale icon cache:** `touch` the app bundle and `lsregister -f` it, then relaunch.
- **Icon Composer:** XcodeGen adds `AppIcon.icon` as one `wrapper.icon` file, compiled with `ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon`. Check renders with `ictool <file>.icon --export-image --platform macOS --rendition Default|Dark|ClearLight|TintedDark …`.
- **Checks in the live app** go through an isolated launch with an invented home (`docs/images/README.md`), never the user's threads. System Events (`AXPress`, reading focus) needs Accessibility for `osascript`; without it, leave the check under Now.
- **Visual checks without the live app:** `screencapture` needs Screen Recording for the agent's terminal; without it, `ImageRenderer` in a throwaway test renders SwiftUI views (glass flat, terminals, `ScrollView`s and some backgrounds blank or a placeholder); forms such as Settings render from an off-screen window with `cacheDisplay`. A new test file needs `xcodegen generate` before it runs.
- **AX `set value` on a SwiftUI text field reaches its binding only when editing ends;** move focus before pressing a button.
- **Signing:** `package.sh` signs with the self-signed "Shoji Local" certificate (Keychain Access › Certificate Assistant, Code Signing) when it's in the keychain, so local builds keep one designated requirement and privacy grants survive updates; `find-identity` without `-v`, since it's untrusted. CI and anyone without it get ad-hoc signing, so privacy grants reset with every update (quarantine: README › Download). App Sandbox stays off (Shoji spawns shells).
- **`package.sh --install`** removes the build's Release and Debug apps and every DMG afterwards (Spotlight indexes `build/`); the Debug app stays while it's running.
- **CI:** the test report comment is found by its `<!-- shoji-test-report -->` first line; fork PRs only get the run summary. Runs on the `xcode-27` label (preview) until a GA label exists. Tags pushed with `GITHUB_TOKEN` trigger no workflows, so `release.yml` tags and releases in one run.

## Terminal checklist

Run by hand with Claude Code in Shoji after every SwiftTerm bump (AGENTS invariant 1), and refresh `Sources/Shoji/ThirdPartyNotices.txt` from the package's LICENSE.

- [ ] Shift+Enter inserts a newline; Option+Enter works with Option as Meta
- [ ] Long reply and scrolling up: no drift, the wheel scrolls (no stray keystrokes)
- [ ] Heavy output (`docker compose up`) stays responsive
- [ ] Same PATH, environment and MCP servers as a normal terminal
- [ ] ⌘-click opens URLs and file paths
- [ ] IME input, copy and paste, selection, emoji and wide characters
- [ ] Window resize and focus switching between panes are smooth

## Open questions

- **Performance:** how many live terminal views before it matters? Keep only SwiftTerm's headless `Terminal` for hidden threads?
- **Noren beyond the dog's own modules:** answering an agent from it (Deny / Approve) is invariant 6 and belongs with the parked Allow once; a file dropped on it to paste into a chosen thread is new ground for the dog. Voice is out (no models).
