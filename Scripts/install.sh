#!/bin/zsh
#
#  install.sh
#  QueueSync › Scripts
#
#  PURPOSE
#  Builds the Release version of QueueSync and installs it as
#  "/Applications/QueueSync.app", replacing any older copy there.
#  Run it again after pulling or making changes to update the app.
#
#  USAGE (from the repository root)
#      Scripts/install.sh
#
#  WHAT IT DOES
#  1. Quits QueueSync if it's running (so the old copy can be replaced).
#  2. Builds the Release configuration into build/Release-DerivedData.
#  3. Replaces /Applications/QueueSync.app with the new build.
#  It touches nothing else: no settings, no Music library, no card.
#
set -euo pipefail
cd "$(dirname "$0")/.."

APP_NAME="QueueSync.app"
BUNDLE_ID="com.emediadesigns.QueueSync"
DERIVED="build/Release-DerivedData"
BUILT_APP="$DERIVED/Build/Products/Release/$APP_NAME"
INSTALLED_APP="/Applications/$APP_NAME"

echo "→ Quitting QueueSync if it's running…"
osascript -e "tell application id \"$BUNDLE_ID\" to quit" >/dev/null 2>&1 || true
sleep 1

# This build is signed locally, with no Developer ID. The Hardened Runtime
# would then refuse the bundled LAME library, and the app wouldn't open.
# release.sh signs with a Developer ID and keeps it on.
echo "→ Building the Release version (this takes a minute)…"
xcodebuild -project QueueSync.xcodeproj -scheme QueueSync -configuration Release \
  -derivedDataPath "$DERIVED" -quiet \
  ENABLE_HARDENED_RUNTIME=NO \
  build

[[ -d "$BUILT_APP" ]] || { echo "Build output not found at $BUILT_APP"; exit 1; }

echo "→ Installing to $INSTALLED_APP…"
rm -rf "$INSTALLED_APP"
ditto "$BUILT_APP" "$INSTALLED_APP"

PLIST="$INSTALLED_APP/Contents/Info.plist"
VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$PLIST" 2>/dev/null || echo "?")
BUILD=$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "$PLIST" 2>/dev/null || echo "?")
COMMIT=$(/usr/libexec/PlistBuddy -c "Print :QueueSyncBuildCommit" "$PLIST" 2>/dev/null || echo "?")
echo "✓ Installed QueueSync $VERSION ($BUILD · $COMMIT). Open it from Applications or Spotlight."
