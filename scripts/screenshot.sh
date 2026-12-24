#!/bin/sh
# Builds, installs and launches the app on a simulator, then saves a screenshot.
# Usage: scripts/screenshot.sh <output.png> [extra launch args...]
set -e
cd "$(dirname "$0")/.."
OUT=$1; shift
UDID=${UDID:-4417F238-A43F-4CBA-8BC8-8CF98933D628}
xcrun simctl boot "$UDID" 2>/dev/null || true
APP=build/DD/Build/Products/Debug-iphonesimulator/TripSplit.app
xcrun simctl install "$UDID" "$APP"
BUNDLE_ID=$(plutil -extract CFBundleIdentifier raw "$APP/Info.plist")
xcrun simctl terminate "$UDID" "$BUNDLE_ID" 2>/dev/null || true
xcrun simctl launch "$UDID" "$BUNDLE_ID" "$@" >/dev/null
sleep ${WAIT:-3}
xcrun simctl io "$UDID" screenshot "$OUT" >/dev/null 2>&1
echo "saved $OUT"
