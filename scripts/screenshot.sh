#!/bin/bash
# GhostHands: Take simulator screenshot
# Usage: ./screenshot.sh [output_path] [udid]
set -euo pipefail

OUTPUT="${1:-/tmp/ghosthands-screenshot.png}"
UDID="${2:-booted}"

xcrun simctl io "$UDID" screenshot --type=png "$OUTPUT" 2>&1
echo '{"action": "screenshot", "path": "'"$OUTPUT"'", "udid": "'"$UDID"'"}'
echo ""
echo "View this screenshot by reading the file: $OUTPUT" >&2
