#!/bin/bash
# Build, install and launch Meteora Music in an iOS simulator.
#
#   ./Tools/run_simulator.sh
#
# Optional environment:
#   DEVICE_NAME      simulator name to create/reuse   (default: Meteora Music Test)
#   METEORA_SERVER / METEORA_USER / METEORA_PASS
#                    auto-login (debug builds only)
set -euo pipefail
cd "$(dirname "$0")/.."

export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
export TMPDIR="$PWD/build/tmp"
mkdir -p "$TMPDIR"

BUNDLE_ID="com.thomaswiebe.jellytune"
APP="build/Build/Products/Debug-iphonesimulator/MeteoraMusic.app"
DEVICE_NAME="${DEVICE_NAME:-Meteora Music Test}"
LOG="$PWD/build/xcodebuild.log"

echo "==> Building"
# Keychain items need the app's signed identity. An unsigned simulator build
# fails every SecItem call with errSecMissingEntitlement on recent iOS
# runtimes, so let Xcode ad-hoc sign this simulator-only build.
if ! xcodebuild -project MeteoraMusic.xcodeproj -scheme MeteoraMusic -configuration Debug \
    -sdk iphonesimulator -derivedDataPath build \
    CODE_SIGN_IDENTITY=- OTHER_SWIFT_FLAGS=-disable-sandbox build > "$LOG" 2>&1; then
  grep -E "error:" "$LOG" | head -20 || tail -40 "$LOG"
  exit 1
fi

echo "==> Locating simulator"
DEVICE_ID=$(xcrun simctl list devices -j | python3 -c '
import json, sys
target = sys.argv[1]
data = json.load(sys.stdin)
for devices in data["devices"].values():
    for device in devices:
        if device["name"] == target and device.get("isAvailable", True):
            print(device["udid"])
            raise SystemExit
' "$DEVICE_NAME" || true)

if [ -z "${DEVICE_ID:-}" ]; then
  echo "    creating \"$DEVICE_NAME\""
  RUNTIME_AND_TYPE=$(xcrun simctl list runtimes -j | python3 -c '
import json, sys
runtimes = [r for r in json.load(sys.stdin)["runtimes"] if r.get("isAvailable", True)]
runtimes = [r for r in runtimes if r.get("supportedDeviceTypes")]
if not runtimes:
    raise SystemExit
runtime = runtimes[-1]
phones = [t for t in runtime["supportedDeviceTypes"] if t["name"].startswith("iPhone")]
preferred = (
    next((t for t in phones if t["name"] == "iPhone 17 Pro Max"), None)
    or next((t for t in phones if "Pro Max" in t["name"]), None)
    or (phones[0] if phones else None)
)
if preferred:
    print(runtime["identifier"] + "\t" + preferred["identifier"])
')
  RUNTIME=$(printf '%s' "$RUNTIME_AND_TYPE" | cut -f1)
  DEVICE_TYPE=$(printf '%s' "$RUNTIME_AND_TYPE" | cut -f2)
  if [ -z "$RUNTIME" ]; then
    echo "No iOS simulator runtime installed. Install one from Xcode > Settings > Components." >&2
    exit 1
  fi
  if [ -z "$DEVICE_TYPE" ]; then
    echo "The installed simulator runtime has no supported iPhone device type." >&2
    exit 1
  fi
  DEVICE_ID=$(xcrun simctl create "$DEVICE_NAME" "$DEVICE_TYPE" "$RUNTIME")
fi

echo "==> Booting $DEVICE_ID"
xcrun simctl boot "$DEVICE_ID" 2>/dev/null || true
xcrun simctl bootstatus "$DEVICE_ID" -b > /dev/null
# Xcode 27 ships Device Hub instead of Simulator.app.
if [ -d /Applications/Xcode.app/Contents/Developer/Applications/Simulator.app ]; then
  open -a /Applications/Xcode.app/Contents/Developer/Applications/Simulator.app \
    --args -CurrentDeviceUDID "$DEVICE_ID" 2>/dev/null || true
elif [ -d /Applications/Xcode.app/Contents/Applications/DeviceHub.app ]; then
  open -a /Applications/Xcode.app/Contents/Applications/DeviceHub.app 2>/dev/null || true
fi

echo "==> Installing"
xcrun simctl uninstall "$DEVICE_ID" "$BUNDLE_ID" 2>/dev/null || true
xcrun simctl install "$DEVICE_ID" "$APP"

echo "==> Launching"
SIMCTL_CHILD_METEORA_SERVER="${METEORA_SERVER:-}" \
SIMCTL_CHILD_METEORA_USER="${METEORA_USER:-}" \
SIMCTL_CHILD_METEORA_PASS="${METEORA_PASS:-}" \
  xcrun simctl launch "$DEVICE_ID" "$BUNDLE_ID" > /dev/null

echo "    running. Screenshot: xcrun simctl io $DEVICE_ID screenshot shot.png"
