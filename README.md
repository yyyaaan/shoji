<div align="center">

<img src="docs/images/icon.png" width="128" height="128" alt="App icon: Hachi the Akita peeking between two shoji panels">

# Hachi no Shoji

*ハチの障子 · Shoji for short*

**A calm, native macOS home for the terminals you keep open all day, and a dog at the notch for the rest of your work.**

Coding agents like Claude Code and Codex sit next to long-running tasks like `pnpm dev`. Hachi lets you know when one of them needs you, and Dogbar, up at the notch, keeps an eye on your reviews, your inbox and your next meeting.

[![CI](https://github.com/yyyaaan/shoji/actions/workflows/ci.yml/badge.svg)](https://github.com/yyyaaan/shoji/actions/workflows/ci.yml)
![macOS 26+](https://img.shields.io/badge/macOS-26%2B-111?logo=apple)
![Swift 6](https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white)
[![License: Apache 2.0](https://img.shields.io/badge/license-Apache%202.0-blue)](LICENSE)

</div>

<p align="center"><img src="docs/images/shoji.png" alt="Shoji with invented threads: a shelf of glass cards (Claude working on a login fix, another Claude asking for permission with Hachi and an orange glow, a finished Codex turn, pnpm dev and docker compose running, a mini notes card), split panes with the Claude Code session and both server logs, and above the window the menu bar with Dogbar's island at rest on the notch, the dog on one side and a meeting countdown on the other"></p>

## Why Shoji

Agent CLIs are at their best in a real terminal, but a dozen terminal tabs hide which agent is waiting on you. Shoji keeps every session (a **thread**) as a glass **card** on a **shelf**, opens the ones you are working with in **panes**, and shows at a glance which agent is working, done, or blocked on your answer.

Shoji is deliberately not an editor, a diff viewer or an agent client. It never talks to a model: Claude Code and Codex stay plain CLIs on your own subscription, and Shoji only hosts their terminals and listens to their hooks. Only Dogbar, its dog at the notch, reads GitHub, Linear and your calendar.

## Features

- **Every thread is your shell.** ⌘N opens one next to the card you're on, and the stones under the lantern open one in any folder of, say, `~/code`. `cd` anywhere, run `claude`, `codex` or `pnpm dev`, quit back to the prompt; the card follows along, named after what an agent is working on. Reopen Shoji and your threads, layout and Claude or Codex conversations come back.
- **Know who needs you.** Every status has its own shape and label. A card that needs you turns orange and brings out Hachi, who also peeks out by the window buttons: one click opens it. Out of sight, a macOS notification says which thread wants you, and the Dock badge keeps the count. A finish you didn't see gets a soft ivory glow, like an unread mark. A mini card has no room for Hachi, so it glows instead.
- **Your shelf, your groups.** Drag cards into place and drop plain bars between them; groups mean whatever you want. Make a card mini, just its name down the side and a status when there is one, for threads you keep around but rarely visit. Mark a card Moon or Mountain from its menu to put it in a group of your own, whatever bar it sits behind. Hover any card for its whole name, what it's doing and its folder. On a busy card, text that doesn't fit rolls by now and then.
- **The Hub.** ⇧⌘H, or the lantern at the top right, swaps the panes for a card per thread, in your shelf's order: what it's waiting on or just did, its folder and git branch, its last lines, and one click into it. Esc goes back.
- **Panes that stay out of the way.** Split any pane in any direction (⌘D, ⇧⌘D, its header's menu, or drop a card on its edge) and drag the gaps to resize. Click a card to go to its thread; ⌥-click brings it to your pane, and dropping a card, or picking it from the chevron beside a pane's name, puts it exactly there. Other panes never change behind your back, so a dev server's log stays put. Closing a thread leaves its pane empty, with a short list to pick the next one from; ⌘W again closes the pane. Closed something by accident? ⇧⌘T brings it back, the agent resumed. Files dropped on a terminal paste their paths, so a screenshot reaches Claude Code.
- **Beside your editor.** Put Shoji in Split View next to a full-screen Zed or Chrome and drag the divider narrow: it turns compact, one column of one or two terminals, each picking its thread from a dropdown. It starts from the right-hand side of your layout; widen it and your full layout is back.
- **Ask Hachi.** ⌘L opens a Spotlight-like field that hands what you type to a command of your own, set in Settings, and shows its reply: a script that opens your files and links, say. After exit code 0 a short reply closes by itself; a longer one, or any other code, keeps the field open. On a MacBook the field opens in the dog's island.
- **Keyboard first.** ⌘K (or the bamboo at the top right) pops up a quick terminal in your thread's folder, in a window that stays while you work in the panes; ⇧⌘K keeps a plain-text scratchpad, the same note as the dog's Memo; ⌃Tab flips back to the thread you were just in, like ⌘Tab; ⌘J finds the next agent waiting on you. Hold ⌘ to see each card's key: 1–9 for ⌘1–9, ⌥1–⌥9 on moon cards, and ⌘/ for every shortcut.
- **Sizes your way.** ⌘+ and ⌘− size the terminal text, View › Interface Size the chrome, and ⌥⌘+ / ⌥⌘− keep one pane bigger or smaller than the rest.
- **Real terminals, native chrome.** SwiftTerm with Metal, your login shell's environment, 10,000 lines of scrollback. Liquid Glass on the chrome; terminals sit on a dark background that lets a little of the window's light through, never blurred.
- **Agents in containers too.** Run `claude` or `codex` in a devcontainer (`devcontainer exec`, `docker exec`) from a thread and its card still shows working, needs you and done. Settings › Shoji copies the hooks to add in the container: Claude Code's into the project's `.claude/settings.local.json` (or the container's `~/.claude/settings.json`), merged with any hooks already there; Codex's as a line at the top of the container's `~/.codex/config.toml`, trusted once in `/hooks`. On the Mac they do nothing.
- **Status from the CLI itself.** Claude Code and Codex report through their own hooks, added per launch, so `~/.claude` and `~/.codex` are never touched. Shoji never scrapes terminal output.

## Dogbar, the dog at the notch

<p align="center"><img src="docs/images/noren.png" width="820" alt="Noren with invented data, three views of the screen's top edge: at rest, the dog with an amber collar left of the notch and paw prints counting down to a meeting right of it; open on Home, a black tray with Linear, review and meeting tiles, a memo card and an aurora of colour along its edge; open on Reviews, the pull request list, each row ending with the lines it changes"></p>

- **A collar for your reviews.** Amber when a PR waits on you, green when it waits on your team, none when the queue is clear. Paw prints, a filling bone or a rolling ball count down the last 20 minutes to your next meeting.
- **An island at the notch.** On a MacBook the dog sits beside the notch. A click, or ⌃⌥D from anywhere, grows a black tray from it, an aurora along its edge, with a tab for each thing it holds. The dog sits left or right of the notch, or stays in the menu bar, the notch bare until then.
- **What it holds.** Your review queue with filters and approval at a glance, Linear's inbox and assigned work, the next meeting, your worktrees (opened in Zed or VS Code), the branches your clones are on, a memo that is also Shoji's scratchpad (⇧⌘K), how much of your Claude plan is used (once switched on in Settings), and Shoji itself (S). A PR leaves the queue when it's approved, by you or a teammate; a comment or requested changes keep it there.
- **⌃⌥L asks Hachi from any app,** in the island, with the command you set for ⌘L; in Shoji, ⌘L opens it there too.
- **⌃⌥P and ⌃⌥M from any app:** your review queue with the first PR picked, so Return opens it, and the memo ready to type in.
- **⌃⌥T translates the clipboard** into English on your Mac with Apple's translation, offline; Google's translation only when you click for it.
- **Or a dropdown in the menu bar.** Without a notch (an external display, a desktop Mac), or if you'd rather, the dog sits in the menu bar with the same things in a glass panel below it.
- **Your shortcut lists.** Keys that keep slipping your mind, for any app, in a plain text file; the dog's Keys (K) and Shoji's ⌘/ both show them.
- **Settings (⌘,).** Shoji's options; the dog's parts, choices and folders; and Connections: GitHub and Linear with a token in your keychain, your orgs, team and workspace, and the calendar. Nothing is built in, and anything not connected simply leaves its place empty.
- **Always there.** It starts with Shoji, and at login once installed with `scripts/package.sh --install`; it keeps running when Shoji quits, and its own Quit quits both. Details in [docs/dogbar.md](docs/dogbar.md).

<p align="center"><img src="docs/images/dogbar.png" width="420" alt="Dogbar's dropdown with invented data: the dog in the menu bar, amber collar and paw prints counting down to a meeting, and its glass panel below"></p>

> [!NOTE]
> Shoji is an early preview (v0). Folder, command and agent status need zsh (the macOS default). For Codex, run `/hooks` once in a Codex session inside Shoji and trust Shoji's hooks: Codex runs no hook you haven't reviewed.

## Requirements

- macOS 26 Tahoe or later
- [Claude Code](https://github.com/anthropics/claude-code) and/or [Codex](https://github.com/openai/codex) (a version with hooks; checked with 0.164) for live agent status
- To build: Xcode 27 (CI uses 27.1) and [XcodeGen](https://github.com/yonaskolb/XcodeGen)

## Install

### Build from source (recommended)

```sh
brew install xcodegen
git clone https://github.com/yyyaaan/shoji.git && cd shoji
scripts/package.sh --install   # Release build into /Applications (without --install: build/Shoji-<version>.dmg)
open /Applications/Shoji.app
```

Apps you build yourself open without a Gatekeeper prompt. `--install` also starts Dogbar, and starts it again at every login. Then open Settings (⌘,) › Connections to connect GitHub and Linear: each token goes in your keychain with `security add-generic-password -s dogbar -a github -U -w` (or `-a linear`), which asks for it.

### Download

Every version merged to `main` publishes a DMG on [Releases](https://github.com/yyyaaan/shoji/releases). These builds are ad-hoc signed and not notarized, so macOS blocks the first launch: open **System Settings › Privacy & Security** and choose **Open Anyway**, or run `xattr -dr com.apple.quarantine /Applications/Shoji.app`.

## Keyboard shortcuts

| Action | Keys |
|---|---|
| New thread (next to the current card) | ⌘N |
| Quick terminal in this folder (closing keeps a running command as a thread) | ⌘K |
| Scratchpad (plain text, kept; the dog's Memo too) | ⇧⌘K |
| Ask Hachi (runs your command; ↑ recent questions) | ⌘L |
| Close thread (asks while something runs); its pane stays empty, ⌘W again closes it | ⌘W |
| Reopen the last closed pane or thread | ⇧⌘T |
| Jump to card 1–9 (hold ⌘ to see the numbers; marked cards skipped) | ⌘1 … ⌘9 |
| Jump to moon card 1–9 (hold ⌘ to see them as ⌥1 … ⌥9) | ⌥⌘1 … ⌥⌘9 |
| Hub (Esc goes back) | ⇧⌘H |
| Show a card in your pane (swaps if it's on screen) | ⌥-click the card |
| Previous thread (hold ⌃ to keep going, like ⌘Tab) | ⌃⇥ / ⌃⇧⇥ |
| Next thread that needs you | ⌘J |
| Next / previous pane | ⌘] / ⌘[ |
| Maximize or restore pane | ⇧⌘↩ |
| Split pane right / down | ⌘D / ⇧⌘D |
| Open the thread's folder in Zed / VS Code | ⇧⌘E / ⌥⇧⌘E |
| Arrange as one / two / three / four panes | ⌃⌘1 / ⌃⌘2 / ⌃⌘3 / ⌃⌘4 |
| Terminal text bigger / smaller / actual size | ⌘+ / ⌘− / ⌘0 |
| This pane's text bigger / smaller / like the others | ⌥⌘+ / ⌥⌘− / ⌥⌘0 |
| Open the dog's island or dropdown, from anywhere | ⌃⌥D |
| Pull requests to review, from anywhere (↩ opens the first) | ⌃⌥P |
| Write in the memo, from anywhere | ⌃⌥M |
| Translate the clipboard, from anywhere | ⌃⌥T |
| Ask Hachi from anywhere (while the island shows) | ⌃⌥L |
| Settings (Shoji's options; what the dog shows; your accounts and the calendar) | ⌘, |
| All shortcuts, plus your own lists for any app and the dog's keys | ⌘/ |

Shortcuts work while a terminal has focus. In agent prompts, Shift+Return inserts a new line.

## How it works

```mermaid
flowchart LR
    CLI["Claude Code · Codex<br/>(in a Shoji pane)"] -- "hook event (JSON)" --> Hook["shoji-hook"]
    Hook -- "Unix socket" --> Server["HookServer"]
    Zsh["zsh integration"] -- "folder · command · exit code<br/>(OSC 1337)" --> PTY
    PTY["SwiftTerm PTY"] -- "title · bell · shell reports · exit" --> Store
    Server -- "StatusEvent" --> Store["ThreadStore"]
    Store --> UI["Cards, panes and Hub"]
```

- Each thread is your login shell with `SHOJI_THREAD_ID` and `SHOJI_SOCKET` in its environment. For zsh, Shoji points `ZDOTDIR` at a tiny loader that restores yours, so your dotfiles load unchanged, then adds prompt hooks that report the folder and each command.
- Typing `claude` or `codex` in a thread runs it with Shoji's hooks for that run only (`--settings` for Claude, a `-c` override for Codex), so `~/.claude` and `~/.codex` are never touched. They call the bundled `shoji-hook`, which forwards the event to Shoji and exits at once, silently when Shoji isn't running, so it never slows the CLI.
- In a container the socket is out of reach, so the copied hooks write the event to the terminal the agent runs in instead, as an `OSC 1337` sequence that `docker exec` carries back to the thread. Those sessions aren't resumed on relaunch, since they live in the container.
- Every status change, from a hook or from the terminal, goes through one path into `ThreadStore`.
- No tmux, no multiplexer: threads persist through each CLI's own resume. On relaunch an agent thread runs `claude --resume <id>` or `codex resume <id>` at its first prompt; any other last command waits at the prompt for you to press Return. An agent unused for 3 days is put to sleep the same way, its resume left at the prompt (Settings › Shoji sets the days; 0 is never).
- Shoji never types into a terminal on its own.
- Dogbar is a second app inside Shoji.app, so it outlives Shoji's ⌘Q. It is the only part that goes online (GitHub's and Linear's APIs, with your tokens, and Google Translate when you click for it; for Claude's usage it runs your own `claude`, which asks Anthropic) or reads your calendar (macOS asks for that in Shoji's name), and it shares the memo and your shortcut lists with Shoji through two files in Shoji's support folder.

## Development

```sh
xcodegen generate     # after cloning and after any project.yml change
xcodebuild -scheme Shoji -derivedDataPath build -destination 'platform=macOS' -skipPackagePluginValidation test
open build/Build/Products/Debug/Shoji.app
```

The Xcode project is generated from `project.yml` and not committed. `-skipPackagePluginValidation` is needed because SwiftTerm runs a build-tool plugin; in Xcode, choose **Trust & Enable** once instead. CI runs the tests on every pull request and posts the results as a comment.

[AGENTS.md](AGENTS.md) is the contributor guide for people and coding agents alike: layout, conventions and the invariants that keep Shoji safe around your CLIs. [PLAN.md](PLAN.md) holds the current state, rules and gotchas; [docs/dogbar.md](docs/dogbar.md) covers Dogbar.

## Roadmap

What's next lives in [PLAN.md](PLAN.md#tasks).

## About the name

Shoji (障子) are the paper sliding panels of a Japanese room: they let the light through and keep things quietly apart. **Hachi no Shoji** means *Hachi's shoji*. Hachi, an Akita, rests behind the panels and only peeks out when one of your threads needs you; the dog at the notch keeps watch outside.

## Acknowledgements

- [SwiftTerm](https://github.com/migueldeicaza/SwiftTerm) by Miguel de Icaza (MIT) powers every terminal.
- Hachi, the Akita, was drawn for Shoji. Design sources live in [docs/design/hachi](docs/design/hachi/README.md).

## License

[Apache License 2.0](LICENSE)
