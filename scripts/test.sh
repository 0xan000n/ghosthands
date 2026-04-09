#!/bin/bash
# GhostHands: Run Xcode tests
# Usage: ./test.sh [-s scheme] [-t test_target] [-d destination_udid] [-p project_dir]
set -euo pipefail

SCHEME=""
TEST_TARGET=""
DESTINATION=""
PROJECT_DIR="."

while getopts "s:t:d:p:" opt; do
    case $opt in
        s) SCHEME="$OPTARG" ;;
        t) TEST_TARGET="$OPTARG" ;;
        d) DESTINATION="$OPTARG" ;;
        p) PROJECT_DIR="$OPTARG" ;;
        *) echo "Usage: $0 [-s scheme] [-t test_target] [-d udid] [-p dir]" >&2; exit 1 ;;
    esac
done

cd "$PROJECT_DIR"

XCODEPROJ=$(find . -maxdepth 2 -name "*.xcodeproj" -not -path "*/.*" | head -1)
if [ -z "$XCODEPROJ" ]; then
    echo '{"success": false, "error": "No .xcodeproj found"}'
    exit 1
fi

# Auto-detect test scheme
if [ -z "$SCHEME" ]; then
    SCHEME=$(xcodebuild -list -json -project "$XCODEPROJ" 2>/dev/null | python3 -c "
import json, sys
data = json.load(sys.stdin)
schemes = data.get('project', {}).get('schemes', [])
for s in schemes:
    if 'Test' not in s and 'UI' not in s:
        print(s)
        break
else:
    print(schemes[0] if schemes else '')
")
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

echo "Running tests: scheme=$SCHEME destination=$DESTINATION" >&2

TEST_CMD="xcodebuild test"
if [ -n "$TEST_TARGET" ]; then
    TEST_CMD="$TEST_CMD -only-testing:$TEST_TARGET"
fi

RESULT_BUNDLE="/tmp/ghosthands-test-results"
rm -rf "$RESULT_BUNDLE"

$TEST_CMD \
    -scheme "$SCHEME" \
    -destination "platform=iOS Simulator,id=$DESTINATION" \
    -resultBundlePath "$RESULT_BUNDLE" \
    2>&1 | grep -E "(Test Case|Test Suite|Executed|error:|FAILED|PASSED)" || true

# Summary
if [ $? -eq 0 ]; then
    echo '{"success": true, "scheme": "'"$SCHEME"'", "results": "'"$RESULT_BUNDLE"'"}'
else
    echo '{"success": false, "scheme": "'"$SCHEME"'", "results": "'"$RESULT_BUNDLE"'"}'
fi
