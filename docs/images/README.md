# README images

- `icon.png`: the app icon, rendered with `ictool`.
- `shoji.png`: the hero, the Shoji window under a menu bar with Dogbar's island at rest on the notch.
- `noren.png`: the island at rest, open on Home and open on Reviews.
- `dogbar.png`: the menu bar dog and its dropdown.

All are made from invented threads and data, never real ones: names, folders, prompts, PRs and the machine's hostname would end up on GitHub. Only windows are captured, never the screen, and the menu bar, notch and wallpaper around them are drawn.

## Retaking the screenshots

Build Debug first. The tools in `tools/` do the rest; `screencapture` needs Screen Recording for your terminal, and the Mac a notch for the island. Leave the Mac alone while they run: a terminal draws only in a window that shows, and a click anywhere folds the island.

1. **Demo home:** `python3 docs/images/tools/setup.py build/dh` writes invented threads, a split layout and terminal scenes under `build/dh` (git ignores `build/`; keep the path short, as the hook socket path must stay under 104 characters). Each thread's `.zshrc` prints its scene (`zdot/scenes/<thread id>.ans`) and sleeps, so no real prompt or agent shows. A scene starts with what Shoji reads from a shell: `ESC ]1337;ShojiEvent=cmd;<command> BEL` (the card's tag and agent) and, for an agent, a title `ESC ]0;✳ <topic> BEL` (the card's name).
2. **Shoji:** `docs/images/tools/run.sh` launches a separate Shoji Debug in that home (`CFFIXED_USER_HOME` gives it its own support folder, threads and socket), drives the cards through hooks a minute or two apart so they show different elapsed times, and captures the window, shadow included, to `build/shoji-raw.png`.
3. **The dog:** `docs/images/tools/dog.sh <stage> <out.png>` launches a demo dog in that home (`--demo`, `docs/dogbar.md` › Running it) and captures its window: the island at `ears`, `home`, `reviews` or another stage, or `dropdown`, which also saves the menu bar icon at 4× to `build/dogicon.png`.
4. **Compose** (`swift docs/images/tools/compose.swift …`; it draws a soft wallpaper, a menu bar and a camera's lens for the notch): `hero build/shoji-raw.png build/ears.png docs/images/shoji.png`, `noren docs/images/noren.png build/ears.png build/home.png build/reviews.png`, and `dropdown build/dropdown.png build/dogicon.png docs/images/dogbar.png`.
5. **Look at every image** before keeping it, then clean up: `kill` the demo Shoji by pid (`tell application id …` may pick your other Debug app) and delete `build/dh`.
