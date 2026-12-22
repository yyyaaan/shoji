# PLAN.md — Shoji

The current state of Shoji: what's next, how it works and what to watch out for. History stays in git and the GitHub releases.

## Status

- **Released:** v0.14.0 (#18): sleeping agents (3 days unused); `cd x; claude` moves the card at once; a Codex alias resumes as Codex; Hachi's head on Dogbar's Shoji button; a held ⌘W closes one thing.
- **Merged, unreleased:** ⌃⌥T translates the clipboard into English in the dog's panel (#19; docs/dogbar.md › Translate).
- **In progress (`ask-box`, v0.15.0):** the Ask box (⌘L) and a review queue that keeps a PR until it's approved; merging publishes v0.15.0 and its DMG, Translate included; then the checks under Now.
- **Blockers:** none.

## Tasks

Priorities follow the user's wishes. Keep items one line, small enough for one PR.

### Now (the user's checks)
- [ ] Review queue: a comment-only review leaves a PR in Me with the amber collar, Request changes too; approving it, or a teammate approving, takes it off
- [ ] Ask box by hand: ⌘L, Choose… a folder; typing, ⇧Return, `/` with ↑↓, Tab and Return, ↑ for recent questions; the first question in a new folder shows Claude's trust prompt; the window grows without a flicker; Esc while Claude works reaches Claude; a click on a pane closes the field but not the chat
- [ ] Ask box, closing: ⌘L after an answer ends the chat and ⇧⌘T brings it back; ⌘L while it works leaves a card; Keep as Thread opens it in a pane; `/exit` closes the window
- [ ] Settings › Shoji › Ask Claude: Choose… and a typed path reach a running Shoji; Edit Instructions opens the folder's `CLAUDE.md`
- [ ] ⌃⌥T on copied Finnish, Chinese and English text in a Debug dog (installed dog quit): the panel opens with the translation on top, no clipboard prompt from macOS; ⌘C copies it; ⌃⌥T again closes; ⌃⌥D afterwards shows no translation; Translate using Google adds Google's below; an empty clipboard and a language not downloaded each say so
- [ ] `cd ~/x; claude` on one line: the card's folder changes as Claude starts, not when it quits
- [ ] Codex through an alias (`alias cx=codex`): after a quit and reopen it comes back with `codex resume`, not `claude --resume`
- [ ] Sleeping agents without the wait: with Shoji quit, set an agent thread's `lastActive` in `threads.json` to `python3 -c 'import time; print(time.time() - 978307200 - 3 * 86400 - 3600)'`; reopened, its resume waits at the prompt, survives a `git pull`, and Return wakes it. With `+ 600` instead of `- 3600` and the thread unfocused, its running agent stops within 25 minutes. Settings › Shoji › Agents fits the tab and turns it off
- [ ] Dogbar's footer: the Shoji button shows Hachi's head, crisp and sized like its neighbours, in light and dark
- [ ] Holding ⌘W over the quick terminal or scratchpad closes only that window; held on a thread, it closes only the thread (its empty pane stays until a second press)
- [ ] Settings › Shoji after a notifications no: allow Shoji in System Settings, click back into Settings, and the toggle returns (Shoji running, not brought forward)
- [ ] Settings in three tabs: a "not connected" note or the calendar tile opens Connections, the dog's ⌘, and gear open Dogbar, Shoji's ⌘, opens Shoji; each tab fits the window
- [ ] One memo after the install (quit Shoji first, or restart it right after; a note that seems missing is in `scratchpad.txt`): the first launch joins the old scratchpad and dogbar memo into `memo.md`; an edit in the dog's Memo shows in an open ⇧⌘K window, and one in ⇧⌘K shows the next time the dog opens
- [ ] ⌘/ shows your lists and the dog's keys on the right; "Edit your lists" (or Settings › Dogbar › Your shortcuts) opens `keys.txt`, and an edit shows in the sheet's next opening and the dog's K
- [ ] ⌘, from a frontmost, full-screen Shoji brings Settings forward, with the dog running and with none
- [ ] A wrong token reads "Token found" in Settings with the fetch's error; the panel's memo takes ⌘V ⌘A ⌘C ⌘X ⌘Z (M, then ↩)
- [ ] A DMG of this branch: Open Anyway on Shoji lets the nested dog start (its calendar prompt comes from Shoji); updating from a DMG while an older dog runs replaces that dog at Shoji's next launch
- [ ] ⌘/ (now 1180 pt wide) in a Split View tile and on the smallest display in use
- [ ] Settings › Connections and Dogbar with your real keychain: GitHub and Linear read Connected; switching a part off hides it from the panel and its keys (M, W); Choose… fills a folder; ⌘V pastes in its fields; typing there with the panel still open stays text; the full panel (PRs, Linear, worktrees, branches) looks as it did in dogbar
- [ ] Dogbar after `scripts/package.sh --install`: one dog, its old choices (editor, browser, countdown) kept; back after a logout; Shoji's ⌘Q leaves it; its … › Quit quits Shoji (asking when busy) and then itself, and keeps both when that's cancelled, after which Shoji's ⌘Q still leaves the dog; calendar asks once and the countdown shows after that answer
- [ ] Floating windows in Split View (compact, a full-screen tile): ⌘K and ⇧⌘K open inside the tile, can be dragged and resized there, and close cleanly
- [ ] Floating windows: ⌘K and ⇧⌘K windows look right (glass header, solid body, rounded corners, shadow), drag by the header, resize from the edges, have no window buttons, and open fresh at the default place each time; clicking a pane leaves them open and typing goes to the pane; ⌘K / ⇧⌘K bring them back, then close them; ⌘W closes the one at the keyboard, else the thread; in Split View (compact) they fit
- [ ] Esc closes the quick terminal at an idle prompt, but reaches vim, fzf's ⌃R, less and Claude Code while they run; Esc during Japanese input cancels the composition only; the Hub's Esc still works with the windows open but not at the keyboard
- [ ] Scratchpad: smart quotes and dashes stay off, undo works, the text survives a quit, ⌘+ / ⌘− size it
- [ ] mdv: Settings › Shoji › Read Markdown with mdv, then ⌘-click a `./x.md`, `~/x.md` or absolute .md path in a pane (bare `x.md` isn't a link in SwiftTerm): a short file stays until q or Esc; a long one pages in your pager (`$MDV_PAGER`, `$PAGER`, else less) and quitting it closes the window; images show; the option off opens .md as before; ⌘-clicking one from an open quick terminal swaps it for the reader, which has the keyboard
- [ ] Restart in your own pane (after `exit`) takes the keyboard without a click; a dead shell's card loses its count badge; a Hub card's branch follows a `git switch` in its thread
- [ ] Card groups: Moon / Mountain in a card's menu (shelf and Hub) mark it; ⌘1–9 skip marked cards and ⌥⌘1–9 reach the moon ones; holding ⌘ or ⌥⌘ badges both ("1", "⌥1"), mountain cards none; ⌥⌘ with a number past the last moon card beeps and types nothing into an agent; ⌃⌘1–4 arrange the panes
- [ ] Cards: the hover peek on full cards; mini cards glowing orange or ivory while Hachi wants them; on busy cards, cut-off text rolling now and then, out of step, and none with Reduce Motion
- [ ] Empty pane in real use: compact rows, maximized, after ⌘K closes and after a relaunch
- [ ] Hub cards on real threads: the last lines skip Claude Code's and Codex's input box, footer and spinner, and the reply shows (else tune `Excerpt`)
- [ ] Accessibility sweep: Interface Size 85–130% at widths near 740 and 1360, compact and ⌘K at 480 pt; VoiceOver, Full Keyboard Access, Increase Contrast, Reduce Transparency, Reduce Motion
- [ ] Not yet seen: a screenshot dragged from Finder onto Claude Code, Codex resuming after quit and reopen, ⌘Q's busy list
- [ ] The terminal checklist below, at the next SwiftTerm bump

### Next
- [ ] Retake `docs/images/shoji.png` and `dogbar.png` (`docs/images/README.md`): the dog's footer now has Hachi's head (the Shoji button) where the preferences menu was

### Later
- [ ] Ask box from anywhere: an App Intent for Spotlight, Siri and Shortcuts feeding the same launch; first try whether Spotlight lists it for a self-signed app, else a global shortcut
- [ ] Hub: a running command's listening ports (libproc on the shell's children) with Open in Browser
- [ ] mdv: Read… in a card's menu (a .md picker in the thread's folder). Not on drop: a file dropped on a pane must still paste its path for agents
- [ ] mdv: a docs pill on a card listing the thread folder's PLAN.md, README and docs/handoffs/*
- [ ] mdv (asks for its author): accept SwiftTerm's XTVERSION reply in `hasPlaceholders` (term.go) so images work without the flag; a watch mode that re-renders on change

### Parked
Only when the user asks.
- [ ] Ask box as a drawn dialog (message bubbles over the CLI's streaming JSON) in place of the terminal: Shoji would draw permission prompts and questions itself, and it changes "not an agent client"
- [ ] "Allow once" from the Hub: only when the prompt is visible on the card, sending exactly the shown keystroke
- [ ] Agents without a terminal: status over a network listener (a localhost TCP listener with a per-launch token, or a mounted socket). The container hooks likely work over SSH to Linux too; untested
- [ ] opencode status and resume: no Claude-style hooks; likely a small JS plugin through `OPENCODE_CONFIG_DIR` forwarding to `shoji-hook`

## Product

A calm command center for the terminals the user already runs all day. Claude Code and Codex stay plain CLIs on their subscriptions; Shoji organizes them, shows what each needs, and gets the user there in one step. Not an editor, diff viewer, file browser or agent client. Dogbar, the menu bar dog, is described in `docs/dogbar.md`.

### Rules
- **Threads are shells:** the card reflects whatever runs; bars and marks have no fixed meaning.
- **Other panes never change behind your back:** a click fills an empty pane or replaces yours; splits, drops and the pane dropdown give exact control.
- **You stop processes yourself:** ⌃C, or Close Thread (which asks); Restart only for a shell that has ended. The one exception: an agent unused for 3 days is put to sleep (Settings › Shoji).
- **Quiet chrome:** glass on surfaces, never on small controls; pane controls on hover; the lantern, stones and bamboo are the only custom glyphs, the bonsai only where no status is.
- **Menus hold actions and what you switch often; set-once options live in Settings** (⌘,), the one settings window, which the dog's process shows (tabs Shoji, Dogbar and Connections) and which writes Shoji's options to Shoji's defaults, posting each change so a running Shoji applies it at once.
- **Git branch from `.git/HEAD`,** never a `git` process in Shoji.
- **Nothing of the user's in code or docs** (accounts, orgs, workspaces, folders): the repo is public; Dogbar's setup is settings with no defaults.
- **Self-signed, not notarized;** merging a `MARKETING_VERSION` bump publishes `vX.Y.Z` with its DMG.
- **Names:** Hachi no Shoji (ハチの障子), Shoji for short; `fi.yan.shoji`, Debug `fi.yan.shoji.debug` (Shoji Debug); the dog `dev.dogbar`, Debug `dev.dogbar.debug`.

### The window
- **One window, two forms, by width** (the Split View divider sets it): full above 720 pt, compact below 680, unchanged in between so a drag doesn't flicker; the window goes down to 480 pt (about 60 columns). Each form has its own panes.
- **Full form:** no title bar; the shelf shares the top row with the window buttons, Hachi's corner below them (empty until something needs you; a click opens it), and a column at the top right: the lantern (Hub), the stones (a new thread in a folder) and the bamboo (⌘K). Panes fill the rest.
- **Compact form** (made for Split View beside a full-screen editor or browser): no shelf; a slim strip with Hachi beside the window buttons; one column of one or two rows. Each time the window narrows it starts from the full layout's right edge: the bottom two panes of its right-hand column, else its last two panes (not saved). ⇧⌘D adds a second row; ⌘D and ⌃⌘2–4 are off.
- **Room light:** panes are `Palette.paneOpacity` (80%) opaque, never blurred, so the backdrop tints them, cool on the left and warm on the right; text, caret, selections and coloured cells stay opaque. The quick terminal stays solid, and Reduce Transparency makes every pane solid.

### Shelf and cards
- Glass cards in the user's order, split into groups by plain bars (no titles, no fixed meaning); scrolls sideways when full. Drag a card onto another to place it before or after (by half); the card menu also has Move Left / Right and Add / Remove Bar Before.
- Card: status icon, a tag for what runs (CLAUDE / CODEX / the command's name), name, subtitle, elapsed time. Hovering a moment shows the whole name and subtitle under it, plus the folder when the subtitle is something else. While working or running, a subtitle that doesn't fit (a mini card's name) slides to its end and back about every 30 s, cards out of step; never with Reduce Motion.
- **Name:** your rename, else a running agent's topic (its terminal title, unless that only names the agent or repeats its command line), else the folder's name, numbered ("shoji 2") only when two threads would read the same, the newer one getting the number. **Subtitle:** the folder; a plain command's command line; an agent's question while it needs you.
- **Mini card** (card menu › Mini Card, full form): 44 pt wide, the status icon (none while idle) over the name in the subtitle's style, reading top to bottom; count badge (9+ above nine), drops and the ⌘ badge work as on a full card. With no room for Hachi, it glows instead while he wants it: orange, or ivory for an unseen finish.
- **Marks** (the user's card groups): the card menu's Moon or Mountain puts a card in one of two groups besides the default, wherever it sits; bars don't change it. Full and Hub cards show the mark's symbol at the end of the name, ivory like the subtitle; mini cards don't.
- Needs-you card: orange border and glow, count badge, Hachi. A turn that finishes unseen keeps its tick with ivory chrome and a soft halo; Settings › Shoji › Show Hachi when an agent finishes also brings Hachi, the corner and ⌘J.

### Panes
- A split tree: split right, left, down or up from the header's Split menu, its right-click menu, ⌘D / ⇧⌘D, or a card dropped on a pane's edge (the half it takes is previewed, only where that split is allowed); the middle of a pane swaps. A new split shows your most recent thread that isn't on screen, else a new shell in that folder. Drag a gap to resize, double-click it to even. Splits that would leave a pane under 320×160 are refused. Panes › ⌃⌘1–4 snaps to one, two columns, three (one tall left) or a grid, keeping your pane and filling from recent threads.
- **Going to a thread** (card click, ⌘1–9 or ⌥⌘1–9, ⌃Tab, ⌘J, Hachi, a notification): on screen, it just takes focus and glows ivory briefly; otherwise it fills an empty pane (yours first), else opens in your pane (with none focused, the least recently used one that isn't waiting for you). Other panes never change behind your back. Any go-to ends a maximize, the maximized pane's own thread included. ⌥-click or Show in This Pane brings it to your pane; dropping a card, or picking it from a pane's dropdown, puts it in that pane, trading places if it's on screen.
- **Pane header:** status, name, folder (giving way to the name when narrow); on hover, or while one has keyboard focus, a chevron (the thread dropdown: the shelf's cards with status, then New Thread), Split and Maximize, whose space is kept so the name never moves. Double-click maximizes; Restart once the shell has ended. In the compact form the name itself is the dropdown.
- Close Pane keeps the thread on the shelf; ⌘W closes the thread (asking while something runs) and leaves its pane **empty**: a centred picker of the threads not on screen (shelf order, bars as separators), New Thread, and Close Pane at the bottom. ↑ ↓ and Return pick; a go-to or a card dropped anywhere on it fills it; ⌘W there closes the pane. The last pane always stays. Empty panes are saved with the layout; the other form just loses the closed thread's pane. ⇧⌘T reopens the latest close this session, newest first: a pane goes back to its spot (the same tree if nothing changed since, else split beside its old neighbour); a thread gets its card place and pane back (the same tree, else the pane it left empty, else beside its old neighbour) and relaunches like after a quit, its agent resumed and a command left at the prompt. Its scrollback is gone. Closing an empty pane isn't reopened.
- Files or text dropped on a pane paste into its terminal (files as escaped paths, like Terminal).

### Getting around
- ⌘1–9 go to the first nine unmarked cards, ⌥⌘1–9 to the first nine moon cards; mountain cards have no keys. Hold ⌘ (or ⌥⌘) on its own for a moment and every card with a key shows it as a badge over its top-leading corner: "1" on unmarked cards, "⌥1" on moon cards; any key or leaving Shoji hides them. A number with no card beeps and never reaches the terminal.
- **Stones** (under the lantern): the folders inside one you choose, home until you do (Choose Folder to List… in the same menu, remembered; hidden folders and app bundles left out). Picking one opens a new thread there, after your card.
- ⌃Tab / ⌃⇧Tab: recent threads like ⌘Tab; a tap returns to the previous one, holding ⌃ shows the list, Esc cancels.
- ⌘K or the bamboo: a quick terminal in the focused thread's folder, in its own **floating window** above Shoji's (not other apps'), wide and a little above centre. Drag it by its header, resize it from its edges; it has no window buttons and opens fresh at the default place every time. It stays while you click and type in the panes beneath, so a command can be copied across. ⌘K brings it back to the keyboard, and from there closes it; ⌘W closes it while it has the keyboard; Esc closes it while nothing runs under its shell; so do `exit` and a click on the lit bamboo. A command still running when it closes becomes a thread beside the focused card. When narrow, its hint takes a second line.
- ⇧⌘K: the **scratchpad**, one plain-text note (no smart quotes or dashes) in the same kind of window, narrower and higher. Esc, ⌘W from it or ⇧⌘K from it close it; its text is saved half a second after typing stops, on close and on quit, to `memo.md`, the dog's Memo too. Shoji watches the file and takes the dog's edits unless it has typing of its own not yet saved.
- ⌘L: the **Ask box**, a Spotlight-like glass field that sends its text to the real `claude` in the Ask folder (Settings › Shoji; none built in, so the first ⌘L offers Choose…, and a missing folder is said, never replaced). No prompt file setting: Claude Code reads the folder's `CLAUDE.md`, `.claude/settings.json` and skills itself. Return sends, ⇧Return adds a line, `/` lists the folder's and the user's skills (Return runs the highlighted one, “Send as typed” the exact text, for Claude's own commands), ↑ in an empty field recent questions, Esc or a click elsewhere in Shoji closes it with unsent text kept. The field grows into the chat: the question on top of Claude's terminal, where follow-ups are typed. The chat is off the shelf until Keep as Thread, or until ⌘L or ⌘W closes it with Claude still busy; one that has answered ends, and ⇧⌘T brings it back.
- Settings › Shoji › **Read Markdown with mdv** (off; greyed out unless the login shell finds `mdv` at launch): ⌘-click a `.md` path in a terminal (SwiftTerm only links paths starting with `/`, `~/`, `./` or `../`; relative ones resolve from the thread's folder), and mdv reads it in the quick terminal's window, in place of an open quick terminal (one running something becomes a thread). A short file stays until q or Esc; a long one pages in your pager (`$MDV_PAGER`, `$PAGER`, else less), and quitting it closes the window too. Off, or another kind of file, opens as before.
- Menus: **Threads** (unmarked cards ⌘1–9, then moon cards ⌥⌘1–9 in their own section, ⌘J, ⌃Tab, Open in VS Code ⌥⇧⌘E / Zed ⇧⌘E), **Panes** (focus, split, close, maximize, layouts), **View** (Hub ⇧⌘H, Interface Size, text sizes). Shoji's options and the container hooks to copy are in Settings › Shoji. No submenus; titles come from the `Shortcut` catalog, which also feeds the ⌘/ sheet.
- **Sizes:** ⌘+ / ⌘− / ⌘0 step the terminal text (50–200%); View › Interface Size scales the chrome (85–130%); ⌥⌘+ / ⌥⌘− / ⌥⌘0 keep one thread levels apart from the rest.
- **Reaching you:** Hachi's corner and count, the Dock badge, and macOS notifications while Shoji's window is out of sight (another Space, minimized or covered). All count the same threads; Settings › Shoji › Notify me when Shoji is away turns notifications off.
- **Sleeping agents** (Settings › Shoji, on): an agent thread with a session to resume and no typing, focus or hook for 3 days by the clock (a weekend stays under it) is relaunched like after a quit, its resume waiting at the prompt for Return; scrollback goes, the resume reprints the chat. Status doesn't matter (an Esc-interrupted Claude stays Working). It stays asleep through relaunches and other commands until its resume runs or an agent turn starts. Checked at launch, before any thread starts, then every 15 minutes.
- ⌘Q asks only when something is busy (working, needs you, running a command, or the quick terminal running one), naming it.

### Hub
- ⇧⌘H or the lantern at the top right (brighter while the Hub shows), full form only (narrowing the window leaves it). It covers the panes, which stay hosted underneath with no terminal holding the keyboard; Esc, a card click or any go-to returns to Threads. ⌘W is off there, since the focused thread is out of sight.
- Top row: Hachi, the thread count, and pills for needs you (a click is ⌘J), finished unseen, working, running and failed; when they don't fit, the pills wrap onto rows below and the corner column stays put. With no pill to show, a bonsai and "All quiet".
- Small cards (from 320 pt), all one height, in shelf order: groups run left to right like the shelf, each a column read top to bottom, with a full-height bar between groups. Spare columns go to the tallest group, as many as it takes to lose a row; with more groups than fit, the Hub also scrolls sideways. Each card: status, name and status pill (none while idle); tag, folder and git branch, elapsed time; one line from hooks or the shell (the question, the agent's last tool, the command, the failure; none while idle, where the screen gets its room); the last 2 lines of its screen (4 when idle), skipping an agent's input box, footer and the two lines above the box; a last row with Open Maximized, Restart once the shell has ended and Hachi when it wants you, then Finder, VS Code and Zed at the end. A click on the card opens the thread; right-click is the card menu.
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
      "command": "claude", "resumeId": "abc123…", "resumeAgent": "claude", "textSteps": -1, "isMini": true, "mark": "moon",
      "lastActive": 787654321.5, "isAsleep": true }
  ],
  "layout": { "root": { "pane": { "id": "6F1C…" } }, "mode": "single", "openThreadIds": ["6F1C…"] }
}
```

- `title`, `textSteps`, `isMini` and `mark` (`moon` or `mountain`) are optional; `folder` follows the shell; `group` / `order` place the card. The array is in creation order, which decides who gets the number among same-named threads; a reopened thread counts as the newest.
- `command` is what ran at the last save and `resumeId` its agent session, `resumeAgent` naming the CLI: a relaunch runs `claude --resume <id>` or `codex resume <id>` at the first prompt (only types it there while `isAsleep`), or leaves `command` at the prompt for Return. `lastActive` (seconds since 2001, 10-minute steps) is the last use.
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

Shell reports from the zsh integration: `cwd;<path>` each prompt and each `cd`, `cmd;<line>` before a command, `done;<code>` after it. Hook transport: `shoji-hook` opens one connection per event to `hook.sock`, the thread id on the first line (then ` claude` or ` codex` from `SHOJI_AGENT`), then the CLI's JSON. In a container (`ContainerHooks`, copied from the Threads menu) the hook writes `hook;<agent>;<base64 JSON>` as a shell report to its agent's terminal instead; the thread is whichever terminal it lands in, the agent comes from the report, and the session id is dropped so nothing resumes on the Mac.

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
- **`claude -- update` still runs the subcommand**, so the Ask box puts a space after a one-word question (`claudePrompt`). In a folder not yet trusted Claude asks first, and a no exits before any session: the chat's window then stays, showing why.
- **The Ask box's chat is a thread** (`ThreadStore.askId`) in `threads` but not in `shelf`: count cards with `shelfOrder`, never `threads`. Its status, hooks, notifications and resume are any thread's; a relaunch shows it as the last card.
- **A terminal draws only in a window macOS calls visible** (`occlusionState`), so a test window behind others shows it blank.
- **Floating windows** (`FloatingPanel`) are `NSPanel`s that can't become main, so Shoji's window stays main: menus act on it and `NSApp.mainWindow` is always it (the Hub clears its first responder through that). A panel's key state is kept (`Popup.isKey`, `Scratchpad.isKey`, `AskBox.isKey`) because ⌘K, ⇧⌘K, ⌘L, ⌘W and the Hub's Esc depend on which window has the keyboard. NSPanel closes on Esc by itself; `cancelOperation` is a no-op and `sendEvent` hands every key-down to Shoji first (flagged when unmodified), except while an input method composes. A key that closes a window has its repeats dropped until it comes up, or a held Esc would reach the pane next in line (Claude Code's interrupt). Closing the quick terminal refocuses a pane only if it had the keyboard. `SwiftTermBackend.focus()` makes its window key, so a go-to from a floating window takes the keyboard back to the panes.
- **Esc closes the quick terminal only when its shell has no child processes** (`proc_listchildpids`), which covers fzf's ⌃R widget, vim and agents even without the zsh integration. A shell with a background job or a prompt daemon (gitstatusd) never closes on Esc.
- **mdv only pages long files.** A short one prints and mdv exits at once, so a reader closes on exit only after a key, modified or not, reached it (quitting the pager); otherwise it stays until q or Esc. A key typed while the login shell is still starting counts too, so such a short file closes as soon as it prints.
- **⌘W is Close Thread, or Close Pane on an empty pane:** `ShojiCommands` replaces `.saveItem`, which also removes Close Window. `focusedPaneId` may be an empty pane; `focusedThreadId` is only ever a thread.
- **`NSApp` is nil during `ShojiApp.init`.** `Notifier` waits for `didFinishLaunchingNotification`; tests never build it, so launch the Debug app after changing launch wiring.
- **Debug notifications** ask once as "Shoji Debug" and post nothing while its window is in sight. `scripts/shoji-hook` with `SHOJI_THREAD_ID` and `SHOJI_SOCKET` raises needs-you without an agent.
- **A Debug Shoji never starts the dog on its own** (`#if !DEBUG` in `DogbarHelper`; only its ⌘, does), so it can't add a second one beside the installed dog. A dog that finds another copy of itself running quits at launch (login and Shoji can both start it). Run the Debug dog by hand (AGENTS › Commands) after quitting the installed one; two dogs both want ⌃⌥D.
- **The scratchpad watches its folder, not `memo.md`:** atomic saves replace the file (a new inode), which a watch on the file itself would lose. Every write in the support folder (`threads.json` too) rereads the memo, which is small.
- **macOS asks for the dog's privacy access on Shoji's behalf** (the app it is nested in): tccd reads Shoji's Info.plist, so the dog's usage texts live in Shoji's too, or the request is refused without a prompt. The grant is Shoji's (System Settings shows Shoji) and the dog's own status check sees it. Diagnose with `/usr/bin/log show --predicate 'process == "tccd"'` (zsh's `log` builtin shadows it).
- **Settings writes another app's defaults:** the dog writes Shoji's options with `UserDefaults(suiteName:)` (Shoji's ID from the enclosing bundle, so Debug pairs with Debug) and sends the values in the distributed notification, since one process's defaults can lag another's write; the dog's `CFPreferencesAppSynchronize` before reading. Shoji rewrites the container hook texts each launch for the Copy buttons.
- **Sign the dog before Shoji:** `package.sh` signs `Contents/Library/LoginItems/Dogbar.app` first, since signing Shoji seals its contents.
- **One Debug Shoji at a time:** a second instance takes over `hook.sock`, and both write `threads.json`.
- **A blank icon in ⌘Tab or the Dock is a stale icon cache:** `touch` the app bundle and `lsregister -f` it, then relaunch.
- **Icon Composer:** XcodeGen adds `AppIcon.icon` as one `wrapper.icon` file, compiled with `ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon`. Check renders with `ictool <file>.icon --export-image --platform macOS --rendition Default|Dark|ClearLight|TintedDark …`.
- **Checks in the live app** go through an isolated launch with an invented home (`docs/images/README.md`, with `open -n -g` and the app's absolute path), never the user's threads. System Events (`AXPress`, reading focus) needs Accessibility for `osascript`; without it, leave the check under Now.
- **Visual checks without the live app:** `screencapture` needs Screen Recording for the agent's terminal; without it, `ImageRenderer` in a throwaway test renders SwiftUI views (glass flat, terminals, `ScrollView`s and some backgrounds blank or a placeholder). A new test file needs `xcodegen generate` before it runs.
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
