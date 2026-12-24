#!/bin/bash
# Build, sign, install and launch Meteora Music on a connected iPhone.
#
# Before the first run:
#   - unlock the iPhone, tap "Trust This Computer"
#   - enable Settings > Privacy & Security > Developer Mode and restart
#   - if asked, trust the Apple Development certificate under
#     Settings > General > VPN & Device Management
#
# Optional environment:
#   METEORA_DEVICE_ID    device UDID (defaults to the first connected iPhone)
#   DEVELOPMENT_TEAM     Apple team ID (defaults to the project's team)
#   METEORA_SIGNING      set to 0 to compile without signing
#
# Free (personal) Apple ID provisioning expires after 7 days. Run this again
# to refresh it; no Xcode project changes are needed.
set -euo pipefail
cd "$(dirname "$0")/.."

export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
export TMPDIR="$PWD/build/tmp"
mkdir -p "$TMPDIR"

BUNDLE_ID="com.thomaswiebe.jellytune"
APP="build/device/Build/Products/Debug-iphoneos/MeteoraMusic.app"
LOG="$PWD/build/device-build.log"
DEVICE_ID="${METEORA_DEVICE_ID:-}"

if [ -z "$DEVICE_ID" ]; then
  DEVICE_ID=$(xcrun devicectl list devices -j - 2>/dev/null | python3 -c '
import json, sys
devices = json.load(sys.stdin).get("result", {}).get("devices", [])
physical = []
for device in devices:
    props = device.get("properties", {})
    hardware = props.get("hardware", {})
    connection = props.get("connection", {})
    if hardware.get("reality") == "physical":
        physical.append(hardware.get("udid", ""))
        if connection.get("state") == "connected":
            print(hardware.get("udid", ""))
            raise SystemExit
# Some Xcode 27 builds report "disconnected" in the list JSON even while
# devicectl can talk to the device; fall back to the paired physical iPhone.
if physical:
    print(physical[0])
' || true)
fi

if [ -z "$DEVICE_ID" ]; then
  echo "No connected physical iPhone found. Connect and unlock it, then try again." >&2
  exit 1
fi

echo "==> Building for $DEVICE_ID"
BUILD_ARGS=(
  -project MeteoraMusic.xcodeproj
  -scheme MeteoraMusic
  -configuration Debug
  -destination "platform=iOS,id=$DEVICE_ID"
  -derivedDataPath build/device
  -allowProvisioningUpdates
  OTHER_SWIFT_FLAGS=-disable-sandbox
)
if [ "${METEORA_SIGNING:-1}" = "0" ]; then
  BUILD_ARGS+=(CODE_SIGNING_ALLOWED=NO)
fi
if [ -n "${DEVELOPMENT_TEAM:-}" ]; then
  BUILD_ARGS+=("DEVELOPMENT_TEAM=$DEVELOPMENT_TEAM")
fi

if ! xcodebuild "${BUILD_ARGS[@]}" build > "$LOG" 2>&1; then
  grep -E "error:|BUILD FAILED" "$LOG" | head -30 || tail -40 "$LOG"
  exit 1
fi

if [ "${METEORA_SIGNING:-1}" = "0" ]; then
  echo "Built (unsigned): $APP"
  exit 0
fi

echo "==> Installing"
xcrun devicectl device install app --device "$DEVICE_ID" "$APP"

echo "==> Launching"
xcrun devicectl device process launch --device "$DEVICE_ID" --terminate-existing "$BUNDLE_ID"
