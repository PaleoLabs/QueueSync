#!/bin/zsh
#
#  check-app-store-build.sh
#  QueueSync › Scripts
#
#  PURPOSE
#  Checks that the App Store build of QueueSync really leaves out firmware
#  install, the update check and the player catalog download (see QueueSync/Core/BuildFeatures.swift).
#  App Review inspects the binary, so "switched off" isn't enough: the
#  code must not be there at all. Fails (exit 1) if:
#    • the app's entitlements include network.client, or lack the sandbox;
#    • the app's binary names any firmware or update-check type, or any of
#      their web addresses or menu titles.
#  As a control, it also fails if it can't find a type that every build
#  has (PathGuard), which would mean the binary can't be read this way.
#
#  USAGE (from the repository root)
#      Scripts/check-app-store-build.sh
#  builds the Release-AppStore configuration into
#  build/AppStore-DerivedData, then checks it. To check an app you already
#  built (an archive's, say):
#      Scripts/check-app-store-build.sh path/to/QueueSync.app
#
set -euo pipefail
cd "$(dirname "$0")/.."

if [[ $# -ge 1 ]]; then
  APP="$1"
else
  DERIVED="build/AppStore-DerivedData"
  xcodebuild -quiet -project QueueSync.xcodeproj -scheme "QueueSync App Store" \
    -configuration Release-AppStore -derivedDataPath "$DERIVED" build
  APP="$DERIVED/Build/Products/Release-AppStore/QueueSync.app"
fi

# Every file in Contents/MacOS: a Debug build keeps its code in
# QueueSync.debug.dylib beside a small QueueSync stub.
binaries=("$APP"/Contents/MacOS/*(N.))
(( ${#binaries} )) || { echo "No app binary in $APP/Contents/MacOS"; exit 1; }

failed=0

# 1. Entitlements: the sandbox, and no network access.
entitlements="$(codesign -d --entitlements - "$APP" 2>/dev/null || true)"
if [[ "$entitlements" != *"com.apple.security.app-sandbox"* ]]; then
  echo "✗ Entitlements: no App Sandbox (is this the App Store build?)"
  failed=1
fi
if [[ "$entitlements" == *"com.apple.security.network.client"* ]]; then
  echo "✗ Entitlements: network.client is granted"
  failed=1
fi

# 2. The binary. A Swift type's name is stored as a string of its own, so
#    type names must match a whole string (`dismissedFirmwareRelease`, a
#    saved setting every build has, isn't the type `FirmwareRelease`).
#    Addresses and menu titles match anywhere.
lines=("${(@f)$(for binary in "${binaries[@]}"; do strings -a "$binary" 2>/dev/null; done)}")
words="${(F)lines}"
if (( ! ${lines[(Ie)PathGuard]} )); then
  echo "✗ Control: PathGuard not found, so this check can't read the binary"
  failed=1
fi
types=(
  # Firmware install (FIRMWARE_INSTALL)
  FirmwareInstaller FirmwareModel FirmwareSources FirmwareUpdateChecker
  FirmwareRelease FirmwareOffer FirmwareInstallSheet FirmwareFinishedSheet
  FirmwareUpdateSection FileDownloader ZipExtractor
  # Update check (UPDATE_CHECK)
  AppUpdateModel AppUpdateChecker UpdateWindow UpdateNoticeView
  # Player catalog download (CATALOG_UPDATE)
  CatalogDownloader CatalogUpdateModel
)
texts=(
  "Install Firmware" "Check for Firmware Updates" "Check for Updates"
  api.github.com en.shanling.com drive.usercontent.google.com q2-pod/releases
  queuesync.emediadesigns.com "Update the player list"
)
for name in "${types[@]}"; do
  if (( ${lines[(Ie)$name]} )); then
    echo "✗ Binary contains the type $name"
    failed=1
  fi
done
for text in "${texts[@]}"; do
  if [[ "$words" == *"$text"* ]]; then
    echo "✗ Binary contains \"$text\""
    failed=1
  fi
done

if (( failed )); then
  echo "App Store build check FAILED: $APP"
  exit 1
fi
echo "✓ App Store build check passed: $APP"
