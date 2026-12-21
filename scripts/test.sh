#!/bin/sh
# Runs SplitCore package tests, then app unit + UI tests on a simulator, and prints coverage.
set -e
cd "$(dirname "$0")/.."
DEST=${DEST:-'platform=iOS Simulator,name=iPhone 17 Pro'}
xcodegen generate --quiet
echo "▶ SplitCore"
(cd Packages/SplitCore && swift test 2>&1 | grep -E "Test run with|error|failed" )
echo "▶ App (unit + UI)"
rm -rf build/TestResults.xcresult
xcodebuild test -project TripSplit.xcodeproj -scheme TripSplit -destination "$DEST" \
  -derivedDataPath build/DD -resultBundlePath build/TestResults.xcresult CODE_SIGNING_ALLOWED=NO "$@" 2>&1 \
  | grep -E "Test run with|Executed [0-9]+ tests|error:|\*\* TEST" | sort -u
xcrun xccov view --report --only-targets build/TestResults.xcresult
