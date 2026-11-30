#!/bin/zsh
#
#  release.sh
#  QueueSync › Scripts
#
#  PURPOSE
#  Builds the Release version of QueueSync signed with your Developer ID,
#  has Apple notarize it, and packs it as a zip with a SHA-256 checksum,
#  ready to attach to a GitHub release.
#
#  ONE-TIME SETUP (nothing here goes in the repository)
#  1. Install your "Developer ID Application" certificate in your keychain
#     (Xcode › Settings › Accounts › Manage Certificates).
#  2. Store notarization credentials under a profile name, using an
#     app-specific password from appleid.apple.com:
#         xcrun notarytool store-credentials "queuesync-notary" \
#             --apple-id "you@example.com" --team-id "YOURTEAMID"
#
#  USAGE (from the repository root; commit your changes first)
#      TEAM_ID=YOURTEAMID Scripts/release.sh
#  Optional: NOTARY_PROFILE=name (default queuesync-notary).
#
#  OUTPUT (in build/release/)
#      QueueSync-<version>.zip      the notarized, stapled app
#      QueueSync-<version>.zip.sha256
#
set -euo pipefail
cd "$(dirname "$0")/.."

: "${TEAM_ID:?Set TEAM_ID to your Apple Developer Team ID}"
NOTARY_PROFILE="${NOTARY_PROFILE:-queuesync-notary}"

if [[ -n "$(git status --porcelain)" ]]; then
  echo "Commit or stash your changes first, so the build number and hash are exact."
  exit 1
fi

APP_NAME="QueueSync.app"
DERIVED="build/release-DerivedData"
OUT="build/release"
BUILT_APP="$DERIVED/Build/Products/Release/$APP_NAME"

echo "→ Building and signing with Developer ID (hardened runtime, secure timestamp)…"
rm -rf "$DERIVED" "$OUT"
mkdir -p "$OUT"
xcodebuild -project QueueSync.xcodeproj -scheme QueueSync -configuration Release \
  -derivedDataPath "$DERIVED" -quiet \
  CODE_SIGN_STYLE=Manual \
  CODE_SIGN_IDENTITY="Developer ID Application" \
  DEVELOPMENT_TEAM="$TEAM_ID" \
  OTHER_CODE_SIGN_FLAGS="--timestamp" \
  CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO \
  build

[[ -d "$BUILT_APP" ]] || { echo "Build output not found at $BUILT_APP"; exit 1; }

echo "→ Checking the signature…"
codesign --verify --deep --strict --verbose=2 "$BUILT_APP"
# Apple rejects apps that carry the debugging entitlement get-task-allow.
if codesign -d --entitlements - "$BUILT_APP" 2>/dev/null | grep -q "get-task-allow"; then
  echo "The app still requests com.apple.security.get-task-allow; Apple would reject it."
  exit 1
fi

PLIST="$BUILT_APP/Contents/Info.plist"
VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$PLIST")
BUILD=$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "$PLIST")
COMMIT=$(/usr/libexec/PlistBuddy -c "Print :QueueSyncBuildCommit" "$PLIST")
ZIP="$OUT/QueueSync-$VERSION.zip"

echo "→ Sending to Apple for notarization (a few minutes)…"
ditto -c -k --keepParent "$BUILT_APP" "$OUT/notarize.zip"
xcrun notarytool submit "$OUT/notarize.zip" --keychain-profile "$NOTARY_PROFILE" --wait
rm "$OUT/notarize.zip"

echo "→ Stapling the notarization ticket…"
xcrun stapler staple "$BUILT_APP"
spctl --assess --type execute --verbose=2 "$BUILT_APP"

echo "→ Packing $ZIP…"
ditto -c -k --keepParent "$BUILT_APP" "$ZIP"
(cd "$OUT" && shasum -a 256 "$(basename "$ZIP")" > "$(basename "$ZIP").sha256")

echo "✓ QueueSync $VERSION ($BUILD · $COMMIT) is ready:"
echo "  $ZIP"
cat "$ZIP.sha256"
