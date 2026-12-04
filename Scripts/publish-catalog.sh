#!/bin/zsh
#
#  publish-catalog.sh
#  QueueSync › Scripts
#
#  PURPOSE
#  Publishes the built-in player catalog (#50, docs/PLAYERS.md §16.6):
#  copies QueueSync/Core/Players/BuiltInPlayers.json to
#  players/v1/catalog.json in a local clone of PaleoLabs/queuesync-players,
#  signs it with the Keychain key (Scripts/catalog-key.swift), checks the
#  signature with the app's own public key, commits and pushes. GitHub
#  Pages then serves it at
#      https://queuesync.emediadesigns.com/players/v1/catalog.json (+ .sig)
#  and the script waits until the live files match what it pushed.
#
#  BEFORE RUNNING
#  Bump "catalogVersion" in BuiltInPlayers.json, commit and push. The
#  script refuses unless:
#    - this repo is clean and its commit is pushed (the public file is
#      always one QueueSync commit's exact BuiltInPlayers.json);
#    - `swift test` passes (it runs it);
#    - catalogVersion is above 1 (the version apps ship with first) and
#      above the live one and the clone's one.
#
#  USAGE (from the repository root)
#      Scripts/publish-catalog.sh
#      Scripts/publish-catalog.sh --dry-run
#          Every check and the signing, in a temporary folder; nothing is
#          copied, committed or pushed.
#  Optional: PLAYERS_REPO=path to the queuesync-players clone (default
#  ../queuesync-players, cloned from GitHub if it isn't there).
#
set -euo pipefail
cd "$(dirname "$0")/.."

DRY_RUN=0
case "${1:-}" in
  "") ;;
  --dry-run) DRY_RUN=1 ;;
  *) echo "Usage: Scripts/publish-catalog.sh [--dry-run]"; exit 2 ;;
esac

SOURCE="QueueSync/Core/Players/BuiltInPlayers.json"
LIVE_URL="https://queuesync.emediadesigns.com/players/v1/catalog.json"
PLAYERS_REPO="${PLAYERS_REPO:-../queuesync-players}"
PLAYERS_REMOTE="https://github.com/PaleoLabs/queuesync-players.git"
TARGET="players/v1/catalog.json"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

fail() { echo "✗ $*" >&2; exit 1; }
version_of() { plutil -extract catalogVersion raw -o - "$1" 2>/dev/null || true; }

# 1. This repo: clean, pushed, tests pass.
echo "→ Checking QueueSync's repo…"
[[ -z "$(git status --porcelain)" ]] || fail "Commit or stash your changes first: the published catalog must be a commit's exact file."
git fetch --quiet
UPSTREAM="$(git rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null)" || fail "This branch has no upstream; push it first."
[[ "$(git rev-parse HEAD)" == "$(git rev-parse '@{u}')" ]] || fail "HEAD isn't the same as $UPSTREAM; push (or pull) first."
COMMIT="$(git rev-parse --short HEAD)"

echo "→ Running swift test…"
swift test >"$WORK/test.log" 2>&1 || { tail -20 "$WORK/test.log"; fail "swift test failed (log above)."; }
grep "Test run with" "$WORK/test.log" | tail -1

# 2. Versions.
VERSION="$(version_of "$SOURCE")"
[[ "$VERSION" == <-> ]] || fail "$SOURCE has no whole-number catalogVersion."
(( VERSION > 1 )) || fail "catalogVersion is $VERSION; apps ship with 1, so a download of 1 is never used. Bump it."

echo "→ Fetching the live catalog…"
HTTP="$(curl -sS -o "$WORK/live.json" -w '%{http_code}' "$LIVE_URL?t=$(date +%s)")" || fail "Couldn't reach $LIVE_URL."
case "$HTTP" in
  200)
    LIVE="$(version_of "$WORK/live.json")"
    [[ "$LIVE" == <-> ]] || fail "The live catalog has no readable catalogVersion."
    ;;
  404) LIVE=0 ;;
  *) fail "$LIVE_URL answered $HTTP." ;;
esac
echo "  live: ${LIVE/#0/none}, this one: $VERSION"
(( VERSION > LIVE )) || fail "catalogVersion $VERSION isn't above the live $LIVE. Bump it."

# 3. The clone.
if [[ ! -d "$PLAYERS_REPO/.git" ]]; then
  echo "→ Cloning $PLAYERS_REMOTE to $PLAYERS_REPO…"
  git clone --quiet "$PLAYERS_REMOTE" "$PLAYERS_REPO"
fi
PLAYERS_REPO="$(cd "$PLAYERS_REPO" && pwd)"
echo "→ Updating $PLAYERS_REPO…"
[[ -z "$(git -C "$PLAYERS_REPO" status --porcelain)" ]] || fail "$PLAYERS_REPO has uncommitted changes."
git -C "$PLAYERS_REPO" pull --quiet --ff-only
if [[ -f "$PLAYERS_REPO/$TARGET" ]]; then
  CLONED="$(version_of "$PLAYERS_REPO/$TARGET")"
  (( VERSION > ${CLONED:-0} )) || fail "The clone already has catalogVersion $CLONED."
elif (( LIVE == 0 )); then
  :
else
  fail "The live site has a catalog but the clone doesn't: is PLAYERS_REPO the right repo?"
fi

# 4. Sign and check with the app's key.
echo "→ Signing (the Keychain may ask to let swift use the key)…"
cp "$SOURCE" "$WORK/catalog.json"
swift Scripts/catalog-key.swift sign "$WORK/catalog.json" >"$WORK/catalog.json.sig"
APP_KEY="$(grep -oE '"[A-Za-z0-9+/]{43}="' QueueSync/Core/Players/CatalogSignature.swift | head -1 | tr -d '"')"
[[ -n "$APP_KEY" ]] || fail "No public key found in CatalogSignature.swift."
swift Scripts/catalog-key.swift verify "$WORK/catalog.json" "$WORK/catalog.json.sig" "$APP_KEY" \
  || fail "The signature doesn't verify with the app's key: the Keychain key isn't the one the app holds."

if (( DRY_RUN )); then
  echo "✓ Dry run: catalogVersion $VERSION (QueueSync $COMMIT) is ready to publish. Nothing was copied or pushed."
  exit 0
fi

# 5. Commit and push.
echo "→ Publishing catalogVersion $VERSION…"
mkdir -p "$PLAYERS_REPO/$(dirname "$TARGET")"
cp "$WORK/catalog.json" "$PLAYERS_REPO/$TARGET"
cp "$WORK/catalog.json.sig" "$PLAYERS_REPO/$TARGET.sig"
git -C "$PLAYERS_REPO" add "$TARGET" "$TARGET.sig"
git -C "$PLAYERS_REPO" commit --quiet -m "Catalog $VERSION" -m "Generated from QueueSync $COMMIT by Scripts/publish-catalog.sh. Don't edit by hand."
git -C "$PLAYERS_REPO" push --quiet

# 6. Wait for Pages and compare.
echo "→ Waiting for GitHub Pages (up to 10 minutes)…"
for attempt in {1..40}; do
  sleep 15
  STAMP="$(date +%s)"
  if curl -sSf -o "$WORK/live.json" "$LIVE_URL?t=$STAMP" 2>/dev/null \
     && curl -sSf -o "$WORK/live.json.sig" "$LIVE_URL.sig?t=$STAMP" 2>/dev/null \
     && cmp -s "$WORK/live.json" "$WORK/catalog.json" \
     && cmp -s "$WORK/live.json.sig" "$WORK/catalog.json.sig"; then
    echo "✓ Live: catalogVersion $VERSION at $LIVE_URL"
    exit 0
  fi
done
fail "Pushed, but the live files still don't match after 10 minutes. Check the Pages build in the queuesync-players repo's Actions tab, then run: curl -s $LIVE_URL | plutil -extract catalogVersion raw -"
