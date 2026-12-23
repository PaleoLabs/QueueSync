#!/bin/zsh
#
#  release.sh
#  QueueSync › Scripts
#
#  PURPOSE
#  Builds the Release version of QueueSync signed with your Developer ID,
#  has Apple notarize it, and packs it as a zip with a SHA-256 checksum,
#  ready to attach to a GitHub release. With --draft it also uploads both
#  to a draft release.
#
#  ONE-TIME SETUP (nothing here goes in the repository)
#  1. Install your "Developer ID Application" certificate in your keychain
#     (Xcode › Settings › Accounts › Manage Certificates).
#  2. Store notarization credentials under a profile name, using an
#     app-specific password from account.apple.com:
#         xcrun notarytool store-credentials "queuesync-notary" \
#             --apple-id "you@example.com" --team-id "YOURTEAMID"
#     A profile you already have for another app of the same team works too.
#
#  USAGE (commit your changes first)
#      Scripts/release.sh            build only
#      Scripts/release.sh --draft    build, then upload to a draft GitHub release
#
#  --draft needs GitHub's command-line tool, signed in (gh auth login), and a
#  copy that matches main on GitHub. It never publishes the release.
#
#  The Team ID comes from the certificate. The first run asks for the profile
#  name and remembers it in ~/.config/queuesync/notary-profile.
#  To override either: TEAM_ID=… NOTARY_PROFILE=… Scripts/release.sh
#
#  OUTPUT (in build/release/)
#      QueueSync.zip      the notarized, stapled app
#      QueueSync.zip.sha256
#
#  Keep the zip's name the same in every release: the website's Download
#  button opens releases/latest/download/QueueSync.zip. The version is in the
#  release's title and tag.
#
set -euo pipefail
cd "$(dirname "$0")/.."

fail() { echo "✗ $1" >&2; exit 1; }

REPO="PaleoLabs/QueueSync"
DRAFT=0
case "${1:-}" in
  "") ;;
  --draft) DRAFT=1 ;;
  *) echo "Usage: Scripts/release.sh [--draft]" >&2; exit 2 ;;
esac

[[ -z "$(git status --porcelain)" ]] \
  || fail "Commit or stash your changes first, so the build number and hash are exact."

# Check everything the upload needs now, rather than after a long build.
if (( DRAFT )); then
  command -v gh >/dev/null && gh auth status --hostname github.com >/dev/null 2>&1 \
    || fail "--draft needs GitHub's command-line tool, signed in: run gh auth login."
  echo "→ Comparing with $REPO on GitHub…"
  HEAD_COMMIT="$(git rev-parse HEAD)"
  MAIN_COMMIT="$(gh api "repos/$REPO/commits/main" --jq .sha)" || fail "Couldn't read main on GitHub."
  [[ "$HEAD_COMMIT" == "$MAIN_COMMIT" ]] \
    || fail "Your copy doesn't match main on GitHub. Pull or push first, so the download matches the code there."
  # Asks Xcode for the app's version, because LAME has a version of its own in the project.
  PLANNED="$(xcodebuild -showBuildSettings -project QueueSync.xcodeproj -target QueueSync -configuration Release 2>/dev/null \
    | sed -nE 's/^ *MARKETING_VERSION = (.*)$/\1/p')" || true
  [[ -n "$PLANNED" ]] || fail "Couldn't read the app's version from the project."
  TAG="v$PLANNED"
  RELEASES="$(gh release list --repo "$REPO" --limit 200 --json tagName,isDraft --jq '.[] | "\(.tagName) \(.isDraft)"')" \
    || fail "Couldn't read the releases on GitHub."
  ! grep -qxF "$TAG false" <<< "$RELEASES" || fail "$TAG is already published. Raise the version number first."
  TAGS="$(gh api "repos/$REPO/git/matching-refs/tags/$TAG" --jq '.[].ref')" || fail "Couldn't read the tags on GitHub."
  ! grep -qxF "refs/tags/$TAG" <<< "$TAGS" \
    || fail "The tag $TAG already exists on GitHub, so the release would point at that commit."
fi

# The Team ID is the code in brackets at the end of the certificate's name.
if [[ -z "${TEAM_ID:-}" ]]; then
  TEAM_ID="$(security find-identity -v -p codesigning \
    | sed -nE 's/.*"Developer ID Application: .*\(([A-Z0-9]{10})\)".*/\1/p' | sort -u)"
  [[ -n "$TEAM_ID" ]] \
    || fail "No Developer ID Application certificate in your keychain. See ONE-TIME SETUP at the top of this script."
  [[ "$TEAM_ID" != *$'\n'* ]] \
    || fail "You have certificates for more than one team. Choose one with TEAM_ID=… Scripts/release.sh:"$'\n'"$TEAM_ID"
fi

SETTINGS="$HOME/.config/queuesync/notary-profile"
NOTARY_PROFILE="${NOTARY_PROFILE:-}"
ASKED=0
if [[ -z "$NOTARY_PROFILE" && -f "$SETTINGS" ]]; then
  NOTARY_PROFILE="$(head -n 1 "$SETTINGS")"
fi
if [[ -z "$NOTARY_PROFILE" ]]; then
  read -r "NOTARY_PROFILE?Notary profile name [queuesync-notary]: " || true
  NOTARY_PROFILE="${NOTARY_PROFILE:-queuesync-notary}"
  ASKED=1
fi

echo "→ Checking the notary profile \"$NOTARY_PROFILE\"…"
xcrun notarytool history --keychain-profile "$NOTARY_PROFILE" >/dev/null \
  || fail "Apple didn't accept that profile. If you haven't saved it yet, run:
  xcrun notarytool store-credentials \"$NOTARY_PROFILE\" --apple-id \"you@example.com\" --team-id \"$TEAM_ID\"
  To use another profile, run NOTARY_PROFILE=name Scripts/release.sh, or delete $SETTINGS to be asked again."
if (( ASKED )); then
  mkdir -p "$(dirname "$SETTINGS")"
  echo "$NOTARY_PROFILE" > "$SETTINGS"
fi

APP_NAME="QueueSync.app"
DERIVED="build/release-DerivedData"
OUT="build/release"
BUILT_APP="$DERIVED/Build/Products/Release/$APP_NAME"

echo "→ Building and signing with Developer ID (hardened runtime, secure timestamp)…"
rm -rf "$DERIVED" "$OUT"
mkdir -p "$OUT"
xcodebuild -project QueueSync.xcodeproj -scheme QueueSync -configuration Release \
  -destination "generic/platform=macOS" \
  -derivedDataPath "$DERIVED" -quiet \
  CODE_SIGN_STYLE=Manual \
  CODE_SIGN_IDENTITY="Developer ID Application" \
  DEVELOPMENT_TEAM="$TEAM_ID" \
  OTHER_CODE_SIGN_FLAGS="--timestamp" \
  CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO \
  build

[[ -d "$BUILT_APP" ]] || fail "Build output not found at $BUILT_APP"

echo "→ Checking the signature…"
codesign --verify --deep --strict --verbose=2 "$BUILT_APP"
# Apple rejects apps that carry the debugging entitlement get-task-allow.
ENTITLEMENTS="$(codesign -d --entitlements - "$BUILT_APP" 2>/dev/null)"
[[ "$ENTITLEMENTS" != *get-task-allow* ]] \
  || fail "The app still requests com.apple.security.get-task-allow; Apple would reject it."

PLIST="$BUILT_APP/Contents/Info.plist"
VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$PLIST")
BUILD=$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "$PLIST")
COMMIT=$(/usr/libexec/PlistBuddy -c "Print :QueueSyncBuildCommit" "$PLIST")
ZIP="$OUT/QueueSync.zip"
(( ! DRAFT )) || [[ "$VERSION" == "$PLANNED" ]] \
  || fail "Built version $VERSION but expected $PLANNED, so nothing was sent to Apple or GitHub."

echo "→ Sending to Apple for notarization (a few minutes)…"
ditto -c -k --keepParent "$BUILT_APP" "$OUT/notarize.zip"
xcrun notarytool submit "$OUT/notarize.zip" --keychain-profile "$NOTARY_PROFILE" --wait
rm "$OUT/notarize.zip"

echo "→ Stapling the notarization ticket…"
xcrun stapler staple "$BUILT_APP"
spctl --assess --type execute --verbose=2 "$BUILT_APP"

echo "→ Packing ${ZIP}…"
ditto -c -k --keepParent "$BUILT_APP" "$ZIP"
(cd "$OUT" && shasum -a 256 "$(basename "$ZIP")" > "$(basename "$ZIP").sha256")

echo "✓ QueueSync $VERSION ($BUILD · $COMMIT) is ready:"
echo "  $ZIP"
cat "$ZIP.sha256"

if (( DRAFT )); then
  echo "→ Uploading to a draft release…"
  if grep -qxF "$TAG true" <<< "$RELEASES"; then
    gh release upload "$TAG" "$ZIP" "$ZIP.sha256" --repo "$REPO" --clobber
    gh release edit "$TAG" --repo "$REPO" --draft --target "$HEAD_COMMIT"
  else
    gh release create "$TAG" "$ZIP" "$ZIP.sha256" --repo "$REPO" --draft \
      --target "$HEAD_COMMIT" --title "QueueSync $VERSION" --notes "Release notes to come."
  fi
  echo "✓ The draft $TAG is on GitHub. Only people who can edit the repository see it until it's published."
fi
