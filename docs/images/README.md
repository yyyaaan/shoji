# README images

- `icon.png`: the app icon, rendered with `ictool`.
- `shoji.png`: the hero, the Shoji window with Dogbar's panel open from the menu bar.
- `dogbar.png`: the menu bar dog and its panel.

All are made from invented threads and data, never real ones: names, folders, prompts, PRs and the machine's hostname would end up on GitHub.

## Retaking the screenshots

Build Debug first. The tools in `tools/` do the rest; `screencapture` needs Screen Recording for your terminal.

1. **Demo home:** `python3 docs/images/tools/setup.py build/dh` writes invented threads, a split layout and terminal scenes under `build/dh` (git ignores `build/`; keep the path short, as the hook socket path must stay under 104 characters). Each thread's `.zshrc` prints its scene (`zdot/scenes/<thread id>.ans`) and sleeps, so no real prompt or agent shows. A scene starts with what Shoji reads from a shell: `ESC ]1337;ShojiEvent=cmd;<command> BEL` (the card's tag and agent) and, for an agent, a title `ESC ]0;✳ <topic> BEL` (the card's name).
2. **Shoji:** `docs/images/tools/run.sh` launches a separate Shoji Debug in that home (`CFFIXED_USER_HOME` gives it its own support folder, threads and socket), drives the cards through hooks a minute or two apart so they show different elapsed times, and captures the window, shadow included, to `build/shoji-raw.png`.
3. **The dog:** set its setup in the demo home (`CFFIXED_USER_HOME=build/dh HOME=build/dh defaults write dev.dogbar.debug primaryRepo acme-web`, likewise `worktreesFolder`), then launch the Debug dog with `open -n -g <Debug Shoji.app>/Contents/Library/LoginItems/Dogbar.app --env CFFIXED_USER_HOME=… --env HOME=… --env DOGBAR_DEMO_ICON=build/dogicon.png --args --demo`. `--demo` fills the panel with invented data and opens it at the screen's top right; `DOGBAR_DEMO_ICON` saves the menu bar icon at 4×. Capture the panel with `screencapture -x -o -l <window id>` to `build/dogpanel.png`.
4. **Compose:** `swift docs/images/tools/compose.swift build/shoji-raw.png build/dogpanel.png build/dogicon.png docs/images/shoji.png` lays the window on a soft background under a menu bar with the dog, its panel hanging below; add `--dog-only` (with the same inputs) for `dogbar.png`.
5. **Clean up:** `kill` the demo apps by pid (`tell application id …` may pick your other Debug app), then delete `build/dh`.
