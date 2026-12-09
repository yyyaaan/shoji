# Writes a demo home for README screenshots: invented threads, a split layout and terminal scenes. Usage: setup.py <home>
import json, os, sys
D = sys.argv[1]
E = "\x1b"
def osc(s): return f"{E}]{s}\x07"
def c(r,g,b): return f"{E}[38;2;{r};{g};{b}m"
def bg(r,g,b): return f"{E}[48;2;{r};{g};{b}m"
R, B, DIM = f"{E}[0m", f"{E}[1m", f"{E}[2m"
grey, white, green, red, orange, blue, purple = c(140,146,160), c(230,233,240), c(120,200,120), c(235,110,110), c(215,119,87), c(116,184,255), c(190,150,255)

ids = {k: f"6F1C0000-0000-4000-8000-00000000000{i}" for i, k in enumerate("ABCDEF", 1)}
os.makedirs(f"{D}/Library/Application Support/Shoji-Debug", exist_ok=True)
for f in ["code/acme-web", "code/acme-api", "notes"]: os.makedirs(f"{D}/{f}", exist_ok=True)
threads = [
    {"id": ids["A"], "folder": "~/code/acme-web", "group": 0, "order": 0},
    {"id": ids["B"], "folder": "~/code/acme-web", "group": 0, "order": 1},
    {"id": ids["C"], "folder": "~/code/acme-api", "group": 0, "order": 2, "mark": "moon"},
    {"id": ids["D"], "folder": "~/code/acme-web", "group": 1, "order": 0},
    {"id": ids["E"], "folder": "~/code/acme-api", "group": 1, "order": 1},
    {"id": ids["F"], "title": "notes", "folder": "~/notes", "group": 1, "order": 2, "isMini": True, "mark": "mountain"},
]
pane = lambda k: {"pane": {"id": ids[k]}}
layout = {"root": {"split": {"axis": "columns", "ratio": 0.56, "first": pane("A"),
          "second": {"split": {"axis": "rows", "ratio": 0.5, "first": pane("D"), "second": pane("E")}}}}}
json.dump({"schemaVersion": 1, "threads": threads, "layout": layout}, open(f"{D}/Library/Application Support/Shoji-Debug/threads.json", "w"))

box = "─" * 66
claude = "".join([
    osc("1337;ShojiEvent=cmd;claude"), osc("0;✳ Keep the return URL on login"),
    f"{grey}> {white}The login page drops ?next= after the OAuth round trip. Keep it.{R}\r\n\r\n",
    f"{white}⏺{R} I'll trace where the return URL gets lost.\r\n\r\n",
    f"{green}⏺{R} {B}Read{R}(src/app/login/page.tsx)\r\n  {grey}⎿  Read 84 lines{R}\r\n\r\n",
    f"{green}⏺{R} {B}Search{R}(pattern: \"next=\", path: \"src\")\r\n  {grey}⎿  Found 3 files{R}\r\n\r\n",
    f"{white}⏺{R} The callback builds its redirect from a fresh URL, so the query is dropped.\r\n  I'll carry {B}next{R} through the OAuth state instead.\r\n\r\n",
    f"{green}⏺{R} {B}Update{R}(src/app/auth/callback/route.ts)\r\n",
    f"  {grey}⎿  Updated src/app/auth/callback/route.ts with 2 additions and 1 removal{R}\r\n",
    f"      {grey}17{R}     const state = await readState(req)\r\n",
    f"      {grey}18{R} {bg(80,30,34)}{red}-   return NextResponse.redirect(new URL(\"/\", req.url)){R}\r\n",
    f"      {grey}18{R} {bg(26,62,38)}{green}+   const next = safeNext(state.next) ?? \"/\"        {R}\r\n",
    f"      {grey}19{R} {bg(26,62,38)}{green}+   return NextResponse.redirect(new URL(next, req.url)){R}\r\n\r\n",
    f"{green}⏺{R} {B}Bash{R}(pnpm vitest run src/app/auth)\r\n  {grey}⎿  ✓ 14 passed (1.9s){R}\r\n\r\n",
    f"{orange}✻ Checking the redirect against open-redirect cases… {grey}(28s · esc to interrupt){R}\r\n\r\n",
    f"{grey}╭{box}╮{R}\r\n{grey}│{R} {white}>{R} {' ' * 63}{grey}│{R}\r\n{grey}╰{box}╯{R}\r\n",
    f"  {grey}? for shortcuts{R}{E}[?25l",
])
pnpm = "".join([
    osc("1337;ShojiEvent=cmd;pnpm dev"),
    f"\r\n{grey}> acme-web@0.4.0 dev{R}\r\n{grey}> next dev --turbopack{R}\r\n\r\n",
    f"   {B}▲ Next.js 16.0.3{R} (Turbopack)\r\n   - Local:        {blue}http://localhost:3000{R}\r\n\r\n",
    f" {green}✓{R} Starting...\r\n {green}✓{R} Ready in 1.1s\r\n",
    f" {grey}○{R} Compiling /login ...\r\n {green}✓{R} Compiled /login in 640ms\r\n",
    f" GET /login {green}200{R} in 812ms\r\n GET /api/session {green}200{R} in 41ms\r\n",
    f" POST /api/auth/callback {blue}302{R} in 96ms\r\n GET /dashboard {green}200{R} in 128ms\r\n",
    f" {green}✓{R} Compiled /settings in 412ms\r\n GET /settings {green}200{R} in 488ms{E}[?25l",
])
docker = "".join([
    osc("1337;ShojiEvent=cmd;docker compose up"),
    f"\r\n[+] Running 3/3\r\n {green}✔{R} Container acme-api-db-1     {green}Running{R}\r\n",
    f" {green}✔{R} Container acme-api-redis-1  {green}Running{R}\r\n {green}✔{R} Container acme-api-api-1    {green}Started{R}\r\n",
    f"Attaching to api-1, db-1, redis-1\r\n",
    f"{blue}db-1    |{R} LOG:  database system is ready to accept connections\r\n",
    f"{purple}redis-1 |{R} Ready to accept connections tcp\r\n",
    f"{orange}api-1   |{R} {{\"level\":\"info\",\"msg\":\"listening\",\"port\":8080}}\r\n",
    f"{orange}api-1   |{R} {{\"msg\":\"GET /search?q=lamp&page=2\",\"status\":200,\"ms\":38}}\r\n",
    f"{orange}api-1   |{R} {{\"msg\":\"GET /search?q=lamp&page=3\",\"status\":200,\"ms\":35}}\r\n",
    f"{orange}api-1   |{R} {{\"msg\":\"POST /export\",\"status\":202,\"ms\":12}}{E}[?25l",
])
scenes = {"A": claude, "B": osc("1337;ShojiEvent=cmd;claude") + osc("0;✳ Retry failed billing webhooks"),
          "C": osc("1337;ShojiEvent=cmd;codex") + osc("0;Paginate search results"), "D": pnpm, "E": docker, "F": ""}
os.makedirs(f"{D}/zdot/scenes", exist_ok=True)
for k, s in scenes.items(): open(f"{D}/zdot/scenes/{ids[k]}.ans", "w").write(s)
open(f"{D}/zdot/.zshrc", "w").write('cat "$ZDOTDIR/scenes/$SHOJI_THREAD_ID.ans"; sleep 86400\n')
print(json.dumps(ids))
