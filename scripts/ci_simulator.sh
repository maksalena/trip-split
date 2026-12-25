#!/bin/sh
# Prints the UDID of an iPhone simulator to test on, creating one if needed.
# Used by CI, where hosted runners sometimes report no simulators right after switching Xcode
# (CoreSimulator hasn't picked up the runtimes yet), so a fixed "name=iPhone 17 Pro" destination fails.
# Usage: UDID=$(scripts/ci_simulator.sh)      (diagnostics go to stderr)
set -e
PREFERRED=${PREFERRED_DEVICE:-"iPhone 17 Pro"}

log() { echo "$@" >&2; }

# Wakes CoreSimulator up and makes it rescan installed runtimes.
xcrun simctl list runtimes >&2 || true

# Newest installed iOS runtime that the selected Xcode can run (not newer than its simulator SDK).
SDK_VERSION=$(xcrun --sdk iphonesimulator --show-sdk-version)
log "Xcode simulator SDK: $SDK_VERSION"
latest_ios_runtime() {
  xcrun simctl list runtimes -j | python3 -c '
import json, sys
version = lambda v: [int(p) for p in v.split(".")][:2]
sdk = version(sys.argv[1])
runtimes = [r for r in json.load(sys.stdin)["runtimes"]
            if r.get("isAvailable") and "iOS" in r["identifier"] and version(r["version"]) <= sdk]
runtimes.sort(key=lambda r: version(r["version"]))
print(runtimes[-1]["identifier"] if runtimes else "")' "$SDK_VERSION"
}

RUNTIME=$(latest_ios_runtime)
if [ -z "$RUNTIME" ]; then
  log "No iOS simulator runtime installed, downloading one (this takes a few minutes)..."
  xcodebuild -downloadPlatform iOS >&2
  RUNTIME=$(latest_ios_runtime)
fi
[ -n "$RUNTIME" ] || { log "Still no iOS simulator runtime available"; exit 1; }
log "Using runtime $RUNTIME"

# An existing available device of the preferred model on that runtime, else any iPhone on it.
UDID=$(xcrun simctl list devices available -j | python3 -c '
import json, sys
runtime, preferred = sys.argv[1], sys.argv[2]
devices = json.load(sys.stdin)["devices"].get(runtime, [])
iphones = [d for d in devices if d["name"].startswith("iPhone")]
match = [d for d in iphones if d["name"] == preferred] or iphones
print(match[0]["udid"] if match else "")' "$RUNTIME" "$PREFERRED")

if [ -z "$UDID" ]; then
  log "No iPhone simulator on $RUNTIME, creating \"$PREFERRED\""
  UDID=$(xcrun simctl create "CI $PREFERRED" "$PREFERRED" "$RUNTIME")
fi
log "Simulator: $UDID"
echo "$UDID"
