#!/bin/zsh
#
#  copy-login-agent.sh
#  QueueSync › Scripts
#
#  PURPOSE
#  Start in the menu bar only (#102). Copies the login launch agent's plist
#  into the app, at Contents/Library/LaunchAgents, where
#  SMAppService.agent(plistName:) looks for it.
#
#  USAGE
#  Run by the app target's "Copy login agent" build phase. Code signing
#  happens after every build phase, so the plist is sealed into the
#  signature.
#
set -euo pipefail

dest="${TARGET_BUILD_DIR}/${CONTENTS_FOLDER_PATH}/Library/LaunchAgents"
mkdir -p "$dest"
cp "${SRCROOT}/Config/com.emediadesigns.QueueSync.LoginItem.plist" "$dest/"
