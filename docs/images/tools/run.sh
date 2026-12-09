#!/bin/sh
# Launches a Shoji Debug in the demo home (setup.py), drives its cards through hooks and captures the window.
set -eu
cd "$(dirname "$0")/../../.."
D=$PWD/build/dh
SOCK="$D/Library/Application Support/Shoji-Debug/hook.sock"
hook() { echo "$2" | SHOJI_SOCKET="$SOCK" SHOJI_THREAD_ID=6F1C0000-0000-4000-8000-00000000000$1 scripts/shoji-hook; }
open -n -g -a "$PWD/build/Build/Products/Debug/Shoji.app" --env CFFIXED_USER_HOME="$D" --env HOME="$D" --env ZDOTDIR="$D/zdot" --args -notifyWhenAway '<false/>'
sleep 6
hook 3 '{"hook_event_name":"UserPromptSubmit","session_id":"demo3"}'
sleep 50
hook 1 '{"hook_event_name":"UserPromptSubmit","session_id":"demo1"}'
hook 2 '{"hook_event_name":"UserPromptSubmit","session_id":"demo2"}'
sleep 80
hook 3 '{"hook_event_name":"Stop"}'
sleep 60
hook 2 '{"hook_event_name":"Notification","notification_type":"permission_prompt","message":"Claude needs your permission to use Bash"}'
sleep 8
PID=$(pgrep -f "$PWD/build/Build/Products/Debug/Shoji.app/Contents/MacOS/Shoji" | head -1)
WINDOW=$(swift - "$PID" <<'SWIFT'
import CoreGraphics
let pid = Int32(CommandLine.arguments[1])!
let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as! [[String: Any]]
if let w = list.first(where: { ($0[kCGWindowOwnerPID as String] as? Int32) == pid && ($0[kCGWindowLayer as String] as? Int) == 0 }) {
    print(w[kCGWindowNumber as String]!)
}
SWIFT
)
screencapture -x -l "$WINDOW" build/shoji-raw.png
echo "build/shoji-raw.png (Shoji pid $PID)"
