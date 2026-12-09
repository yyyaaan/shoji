#!/bin/sh
# Builds a universal Release Shoji.app and wraps it in build/Shoji-<version>.dmg. Not notarized.
# Signed with the "Shoji Local" self-signed certificate when it's in the keychain (macOS privacy grants then
# survive updates), ad-hoc otherwise (CI). SHOJI_SIGN_IDENTITY names another certificate.
# Usage: scripts/package.sh [--install] [version]
#   --install  puts the app in /Applications instead of a DMG, (re)starts Dogbar from it with a login LaunchAgent,
#              then removes the build's apps and DMGs so Spotlight finds only the installed Shoji.
set -eu
cd "$(dirname "$0")/.."

INSTALL=
if [ "${1:-}" = "--install" ]; then INSTALL=1; shift; fi
VERSION="${1:-$(sed -n 's/^ *MARKETING_VERSION: *"\(.*\)"/\1/p' project.yml)}"
APP=build/Build/Products/Release/Shoji.app
DEBUG_APP=build/Build/Products/Debug/Shoji.app
STAGE=build/dmg
DMG="build/Shoji-$VERSION.dmg"
IDENTITY="${SHOJI_SIGN_IDENTITY:-Shoji Local}"
DOG=Contents/Library/LoginItems/Dogbar.app

xcodegen generate --quiet
xcodebuild -scheme Shoji -configuration Release -derivedDataPath build \
  -destination 'generic/platform=macOS' -skipPackagePluginValidation \
  MARKETING_VERSION="$VERSION" CURRENT_PROJECT_VERSION="${BUILD_NUMBER:-1}" \
  -quiet build

# Not -v: a self-signed certificate is "not trusted", which codesign doesn't mind.
if security find-identity -p codesigning | grep -qF "\"$IDENTITY\""; then
  # Inside out: the dog's app first, then Shoji's seal over it.
  codesign --force --sign "$IDENTITY" "$APP/$DOG"
  codesign --force --sign "$IDENTITY" "$APP"
  codesign --verify --strict "$APP"
  echo "Signed with $IDENTITY" >&2
fi

if [ -n "$INSTALL" ]; then
  # The dog starts at login from a LaunchAgent. It takes standalone dogbar's label, replacing it, so there's one dog.
  AGENT="$HOME/Library/LaunchAgents/dev.dogbar.plist"
  launchctl bootout "gui/$(id -u)/dev.dogbar" 2>/dev/null || true
  pkill -f "/Applications/Shoji.app/$DOG/" || true
  # Replaced, not overwritten: writing into a running signed app's bundle can crash it.
  rm -rf /Applications/Shoji.app
  ditto "$APP" /Applications/Shoji.app
  mkdir -p "$(dirname "$AGENT")"
  cat > "$AGENT" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>dev.dogbar</string>
  <key>ProgramArguments</key><array><string>/Applications/Shoji.app/$DOG/Contents/MacOS/Dogbar</string></array>
  <key>RunAtLoad</key><true/>
</dict></plist>
PLIST
  # Right after a bootout, launchd can still be tearing the old job down and refuse with an I/O error.
  for try in 1 2 3 4 5; do
    launchctl bootstrap "gui/$(id -u)" "$AGENT" 2>/dev/null && break
    [ "$try" = 5 ] && echo "Dogbar's LaunchAgent didn't start; run: launchctl bootstrap gui/$(id -u) $AGENT" >&2
    sleep 1
  done
  rm -rf "$APP" "$APP.dSYM" "$STAGE" build/Shoji-*.dmg
  if pgrep -qf "$PWD/$DEBUG_APP/"; then
    echo "Shoji Debug is running, so its build stays." >&2
  else
    rm -rf "$DEBUG_APP"
  fi
  echo /Applications/Shoji.app
  exit 0
fi

rm -rf "$STAGE" "$DMG"
mkdir -p "$STAGE"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
hdiutil create -volname Shoji -srcfolder "$STAGE" -format UDZO -quiet "$DMG"
echo "$DMG"
