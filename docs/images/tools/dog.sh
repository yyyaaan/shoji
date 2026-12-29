#!/bin/sh
# Launches a demo dog in the demo home (setup.py) and captures its window: the island at a stage, or the dropdown.
# Usage: dog.sh <ears|home|reviews|worktrees|memo|keys|ask|translate|dropdown> <out.png>
# A click anywhere folds the island, so leave the Mac alone meanwhile and look at the result.
set -eu
cd "$(dirname "$0")/../../.."
D=$PWD/build/dh
STAGE=$1
case $STAGE in dropdown) ARGS="--demo" ;; translate) ARGS="--demo --island=translate --translate" ;; *) ARGS="--demo --island=$STAGE" ;; esac
# shellcheck disable=SC2086
CFFIXED_USER_HOME="$D" HOME="$D" DOGBAR_DEMO_ICON="$PWD/build/dogicon.png" \
    build/Build/Products/Debug/Shoji.app/Contents/Library/LoginItems/Dogbar.app/Contents/MacOS/Dogbar \
    $ARGS -primaryRepo acme-web -worktreesFolder "~/code/worktrees" >/dev/null 2>&1 &
PID=$!
trap 'kill "$PID" 2>/dev/null' EXIT
# The countdown and an on-device translation take a moment to show.
sleep 4
WINDOW=$(swift - "$PID" <<'SWIFT'
import CoreGraphics
let pid = Int32(CommandLine.arguments[1])!
let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as! [[String: Any]]
func area(_ w: [String: Any]) -> CGFloat { let b = w[kCGWindowBounds as String] as! [String: CGFloat]; return b["Width"]! * b["Height"]! }
if let w = list.filter({ ($0[kCGWindowOwnerPID as String] as? Int32) == pid }).max(by: { area($0) < area($1) }) { print(w[kCGWindowNumber as String]!) }
SWIFT
)
screencapture -x -o -l "$WINDOW" "$2"
echo "$2"
