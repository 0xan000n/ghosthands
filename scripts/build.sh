#!/bin/bash
# GhostHands: Build an iOS/macOS app
# Usage: ./build.sh [-s scheme] [-d destination_udid] [-c configuration] [-p project_dir] [-q]
set -euo pipefail

SCHEME=""
DESTINATION=""
CONFIG="Debug"
PROJECT_DIR="."
QUIET=""
DERIVED_DATA="/tmp/ghosthands-build"

while getopts "s:d:c:p:q" opt; do
    case $opt in
        s) SCHEME="$OPTARG" ;;
        d) DESTINATION="$OPTARG" ;;
        c) CONFIG="$OPTARG" ;;
        p) PROJECT_DIR="$OPTARG" ;;
        q) QUIET="-quiet" ;;
        *) echo "Usage: $0 [-s scheme] [-d udid] [-c Debug|Release] [-p dir] [-q]" >&2; exit 1 ;;
    esac
done

cd "$PROJECT_DIR"

# Auto-detect project
XCODEPROJ=$(find . -maxdepth 2 -name "*.xcodeproj" -not -path "*/.*" | head -1)
if [ -z "$XCODEPROJ" ]; then
    echo '{"success": false, "error": "No .xcodeproj found"}'
    exit 1
fi

# Auto-detect scheme if not provided
if [ -z "$SCHEME" ]; then
    SCHEME=$(xcodebuild -list -json -project "$XCODEPROJ" 2>/dev/null | python3 -c "
import json, sys
data = json.load(sys.stdin)
schemes = data.get('project', {}).get('schemes', [])
# Pick first non-test scheme
for s in schemes:
    if 'Test' not in s and 'UI' not in s:
        print(s)
        break
else:
    print(schemes[0] if schemes else '')
")
fi

# Auto-detect booted simulator if no destination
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

if [ -z "$DESTINATION" ]; then
    echo '{"success": false, "error": "No booted simulator. Run: xcrun simctl boot <device_name>"}'
    exit 1
fi

echo "Building $SCHEME for $DESTINATION ($CONFIG)..." >&2

BUILD_LOG="/tmp/ghosthands-build.log"

if xcodebuild build \
    -scheme "$SCHEME" \
    -destination "platform=iOS Simulator,id=$DESTINATION" \
    -configuration "$CONFIG" \
    -derivedDataPath "$DERIVED_DATA" \
    $QUIET \
    2>&1 | tee "$BUILD_LOG" | grep -E "(error:|warning:|BUILD SUCCEEDED|BUILD FAILED)" ; then

    # Find the built .app
    APP_PATH=$(find "$DERIVED_DATA/Build/Products/$CONFIG-iphonesimulator" -name "*.app" -maxdepth 1 -type d 2>/dev/null | head -1)

    echo ""
    echo '{"success": true, "scheme": "'"$SCHEME"'", "app_path": "'"$APP_PATH"'", "destination": "'"$DESTINATION"'", "configuration": "'"$CONFIG"'"}'
else
    # Extract errors
    ERRORS=$(grep -c "error:" "$BUILD_LOG" 2>/dev/null || echo "0")
    WARNINGS=$(grep -c "warning:" "$BUILD_LOG" 2>/dev/null || echo "0")
    echo '{"success": false, "errors": '"$ERRORS"', "warnings": '"$WARNINGS"', "log": "'"$BUILD_LOG"'"}'
    exit 1
fi
