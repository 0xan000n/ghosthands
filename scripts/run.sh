#!/bin/bash
# GhostHands: Build, install, and launch an app on the simulator
# Usage: ./run.sh [-s scheme] [-d destination_udid] [-p project_dir] [-b bundle_id]
# This is the all-in-one command: build + install + launch + screenshot
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
SCHEME=""
DESTINATION=""
PROJECT_DIR="."
BUNDLE_ID=""

while getopts "s:d:p:b:" opt; do
    case $opt in
        s) SCHEME="$OPTARG" ;;
        d) DESTINATION="$OPTARG" ;;
        p) PROJECT_DIR="$OPTARG" ;;
        b) BUNDLE_ID="$OPTARG" ;;
        *) echo "Usage: $0 [-s scheme] [-d udid] [-p dir] [-b bundle_id]" >&2; exit 1 ;;
    esac
done

cd "$PROJECT_DIR"

# Step 1: Build
echo "=== Step 1: Building ===" >&2
BUILD_ARGS="-p $PROJECT_DIR"
[ -n "$SCHEME" ] && BUILD_ARGS="$BUILD_ARGS -s $SCHEME"
[ -n "$DESTINATION" ] && BUILD_ARGS="$BUILD_ARGS -d $DESTINATION"
BUILD_ARGS="$BUILD_ARGS -q"

bash "$SCRIPT_DIR/build.sh" $BUILD_ARGS 2>&1 | tail -3

# Find built app
APP_PATH=$(find /tmp/ghosthands-build/Build/Products -name "*.app" -maxdepth 2 -type d 2>/dev/null | head -1)
if [ -z "$APP_PATH" ]; then
    echo '{"success": false, "error": "Build succeeded but no .app found"}'
    exit 1
fi

# Auto-detect booted simulator
if [ -z "$DESTINATION" ]; then
    DESTINATION=$(xcrun simctl list devices booted --json 2>/dev/null | python3 -c "
import json, sys
data = json.load(sys.stdin)
for runtime, devs in data.get('devices', {}).items():
    for d in devs:
        if d['state'] == 'Booted':
            print(d['udid'])
            sys.exit(0)
print('')
")
fi

# Step 2: Install
echo "=== Step 2: Installing ===" >&2
xcrun simctl install "$DESTINATION" "$APP_PATH" 2>&1

# Step 3: Launch
echo "=== Step 3: Launching ===" >&2
if [ -z "$BUNDLE_ID" ]; then
    # Extract bundle ID from Info.plist
    BUNDLE_ID=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$APP_PATH/Info.plist" 2>/dev/null || echo "")
fi

if [ -n "$BUNDLE_ID" ]; then
    # Terminate existing instance first
    xcrun simctl terminate "$DESTINATION" "$BUNDLE_ID" 2>/dev/null || true
    sleep 0.3
    xcrun simctl launch "$DESTINATION" "$BUNDLE_ID" 2>&1
fi

# Step 4: Wait for UI to stabilize, then screenshot
echo "=== Step 4: Waiting for app to stabilize ===" >&2
SCREENSHOT="/tmp/ghosthands-run-screenshot.png"
PREV_SCREENSHOT="/tmp/ghosthands-run-prev.png"
MAX_WAIT=15  # max seconds to wait
STABLE_COUNT=0
NEEDED=2  # consecutive identical screenshots to consider stable
ELAPSED=0

# Initial delay for app to start rendering
sleep 1
xcrun simctl io "$DESTINATION" screenshot "$PREV_SCREENSHOT" 2>/dev/null

while [ $ELAPSED -lt $MAX_WAIT ]; do
    sleep 1
    ELAPSED=$((ELAPSED + 1))
    xcrun simctl io "$DESTINATION" screenshot "$SCREENSHOT" 2>/dev/null

    # Compare screenshots by file hash (identical pixels = identical hash)
    PREV_HASH=$(md5 -q "$PREV_SCREENSHOT" 2>/dev/null || md5sum "$PREV_SCREENSHOT" 2>/dev/null | cut -d' ' -f1)
    CURR_HASH=$(md5 -q "$SCREENSHOT" 2>/dev/null || md5sum "$SCREENSHOT" 2>/dev/null | cut -d' ' -f1)

    if [ "$PREV_HASH" = "$CURR_HASH" ]; then
        STABLE_COUNT=$((STABLE_COUNT + 1))
        if [ $STABLE_COUNT -ge $NEEDED ]; then
            echo "UI stabilized after ${ELAPSED}s" >&2
            break
        fi
    else
        STABLE_COUNT=0
        cp "$SCREENSHOT" "$PREV_SCREENSHOT"
    fi
done

if [ $ELAPSED -ge $MAX_WAIT ]; then
    echo "Timed out waiting for stable UI (${MAX_WAIT}s), using last screenshot" >&2
fi

rm -f "$PREV_SCREENSHOT"

echo ""
echo '{"success": true, "app": "'"$APP_PATH"'", "bundle_id": "'"$BUNDLE_ID"'", "screenshot": "'"$SCREENSHOT"'", "stabilized_after_seconds": '"$ELAPSED"'}'
echo ""
echo "View the app by reading: $SCREENSHOT" >&2
