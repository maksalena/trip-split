#!/bin/sh
# Generates App Store screenshots for every language using demo data, at the native resolution of each
# display class App Store Connect asks for:
#   iPhone 6.9" (iPhone 17 Pro Max) -> 1320x2868
#   iPhone 6.3" (iPhone 17 Pro)     -> 1206x2622
# Usage: scripts/appstore_screenshots.sh
#   -> fastlane/screenshots/<locale>/iPhone<size>-NN-name.png (fastlane deliver layout; it picks the slot by resolution)
# Also copies the English 6.9" set into docs/screenshots for the README (full resolution).
set -e
cd "$(dirname "$0")/.."
OUT=fastlane/screenshots
APP=build/DD/Build/Products/Debug-iphonesimulator/TripSplit.app

xcodegen generate --quiet
xcodebuild build -project TripSplit.xcodeproj -scheme TripSplit -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath build/DD CODE_SIGNING_ALLOWED=NO -quiet
# Read the bundle id from the fresh build, so a stale install under an old id is never launched.
BUNDLE_ID=$(plutil -extract CFBundleIdentifier raw "$APP/Info.plist")

# Start from a clean set so renamed or removed screens don't linger.
rm -f "$OUT"/en-US/*.png "$OUT"/ru/*.png

for DEVICE in "6.9:iPhone 17 Pro Max" "6.3:iPhone 17 Pro"; do
  SIZE=${DEVICE%%:*}
  NAME=${DEVICE#*:}
  UDID=$(xcrun simctl list devices available | grep "$NAME (" | head -1 | grep -oE '[0-9A-F-]{36}')
  [ -n "$UDID" ] || { echo "Simulator '$NAME' not found"; exit 1; }
  echo "▶ $NAME ($SIZE\")"
  xcrun simctl boot "$UDID" 2>/dev/null || true
  xcrun simctl bootstatus "$UDID" -b >/dev/null
  xcrun simctl status_bar "$UDID" override --time "9:41" --batteryState charged --batteryLevel 100 \
    --cellularMode active --cellularBars 4 --wifiBars 3
  xcrun simctl ui "$UDID" appearance light
  xcrun simctl install "$UDID" "$APP"

  for LANG in en ru; do
    LOCALE=$([ "$LANG" = ru ] && echo ru_RU || echo en_US)
    DIR=$([ "$LANG" = ru ] && echo ru || echo en-US)
    mkdir -p "$OUT/$DIR"
    i=1
    for ROUTE in list detail balances editExpense stats; do
      xcrun simctl terminate "$UDID" "$BUNDLE_ID" 2>/dev/null || true
      if [ "$ROUTE" = list ]; then
        xcrun simctl launch "$UDID" "$BUNDLE_ID" -demoData -AppleLanguages "($LANG)" -AppleLocale "$LOCALE" >/dev/null
      else
        xcrun simctl launch "$UDID" "$BUNDLE_ID" -demoData -route "$ROUTE" -AppleLanguages "($LANG)" -AppleLocale "$LOCALE" >/dev/null
      fi
      sleep 4
      FILE="$OUT/$DIR/iPhone$SIZE-0$i-$ROUTE.png"
      xcrun simctl io "$UDID" screenshot "$FILE" >/dev/null 2>&1
      echo "  $FILE"
      i=$((i + 1))
    done
  done
  xcrun simctl status_bar "$UDID" clear
done

mkdir -p docs/screenshots
for FILE in "$OUT"/en-US/iPhone6.9-*.png; do
  # Full resolution: GitHub scales it down sharply on any display.
  cp "$FILE" "docs/screenshots/$(basename "$FILE" | sed 's/^iPhone6\.9-//')"
done
