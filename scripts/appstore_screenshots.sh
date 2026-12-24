#!/bin/sh
# Generates App Store screenshots (6.9" iPhone, 1320x2868) for every language using demo data.
# Usage: scripts/appstore_screenshots.sh   -> fastlane/screenshots/<locale>/NN-name.png (fastlane deliver layout)
# Also refreshes the small README previews in docs/screenshots from the English set.
set -e
cd "$(dirname "$0")/.."
DEVICE_NAME=${DEVICE_NAME:-"iPhone 17 Pro Max"}
UDID=$(xcrun simctl list devices available | grep "$DEVICE_NAME (" | head -1 | grep -oE '[0-9A-F-]{36}')
OUT=fastlane/screenshots
xcodegen generate --quiet
xcodebuild build -project TripSplit.xcodeproj -scheme TripSplit -destination "id=$UDID" \
  -derivedDataPath build/DD CODE_SIGNING_ALLOWED=NO -quiet
xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b >/dev/null
xcrun simctl status_bar "$UDID" override --time "9:41" --batteryState charged --batteryLevel 100 \
  --cellularMode active --cellularBars 4 --wifiBars 3
xcrun simctl ui "$UDID" appearance light
xcrun simctl install "$UDID" build/DD/Build/Products/Debug-iphonesimulator/TripSplit.app

for LANG in en ru; do
  LOCALE=$([ "$LANG" = ru ] && echo ru_RU || echo en_US)
  DIR=$([ "$LANG" = ru ] && echo ru || echo en-US)
  mkdir -p "$OUT/$DIR"
  i=1
  for ROUTE in list detail balances editExpense stats; do
    xcrun simctl terminate "$UDID" com.tripsplit.app 2>/dev/null || true
    if [ "$ROUTE" = list ]; then
      xcrun simctl launch "$UDID" com.tripsplit.app -demoData -AppleLanguages "($LANG)" -AppleLocale "$LOCALE" >/dev/null
    else
      xcrun simctl launch "$UDID" com.tripsplit.app -demoData -route "$ROUTE" -AppleLanguages "($LANG)" -AppleLocale "$LOCALE" >/dev/null
    fi
    sleep 4
    xcrun simctl io "$UDID" screenshot "$OUT/$DIR/0$i-$ROUTE.png" >/dev/null 2>&1
    echo "  $DIR/0$i-$ROUTE.png"
    i=$((i + 1))
  done
done
xcrun simctl status_bar "$UDID" clear

mkdir -p docs/screenshots
for FILE in "$OUT"/en-US/*.png; do
  sips -Z 1280 "$FILE" --out "docs/screenshots/$(basename "$FILE")" >/dev/null
done
