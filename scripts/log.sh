#!/bin/bash
# GhostHands: Stream or capture simulator logs
# Usage: ./log.sh [options]
#   ./log.sh -b <bundle_id>     - Filter by app bundle ID
#   ./log.sh -s <subsystem>     - Filter by subsystem
#   ./log.sh -p <process_name>  - Filter by process name
#   ./log.sh -t <seconds>       - Capture for N seconds (default: 3)
#   ./log.sh -l <level>         - Min level: default/info/debug/error/fault
#   ./log.sh -u <udid>          - Target device UDID (default: booted)
set -euo pipefail

BUNDLE_ID=""
SUBSYSTEM=""
PROCESS=""
TIMEOUT=3
LEVEL="default"
UDID="booted"

while getopts "b:s:p:t:l:u:" opt; do
    case $opt in
        b) BUNDLE_ID="$OPTARG" ;;
        s) SUBSYSTEM="$OPTARG" ;;
        p) PROCESS="$OPTARG" ;;
        t) TIMEOUT="$OPTARG" ;;
        l) LEVEL="$OPTARG" ;;
        u) UDID="$OPTARG" ;;
        *) echo "Usage: $0 [-b bundle_id] [-s subsystem] [-p process] [-t seconds] [-l level] [-u udid]" >&2; exit 1 ;;
    esac
done

# Resolve UDID if "booted"
if [ "$UDID" = "booted" ]; then
    UDID=$(xcrun simctl list devices booted --json 2>/dev/null | python3 -c "
import json, sys
data = json.load(sys.stdin)
for runtime, devs in data.get('devices', {}).items():
    for d in devs:
        if d['state'] == 'Booted':
            print(d['udid'])
            sys.exit(0)
")
fi

# Build predicate
PREDICATE=""
if [ -n "$SUBSYSTEM" ]; then
    PREDICATE="subsystem == \"$SUBSYSTEM\""
elif [ -n "$PROCESS" ]; then
    PREDICATE="process == \"$PROCESS\""
elif [ -n "$BUNDLE_ID" ]; then
    # Extract process name from bundle ID (last component)
    PROC_NAME=$(echo "$BUNDLE_ID" | rev | cut -d. -f1 | rev)
    PREDICATE="process == \"$PROC_NAME\""
fi

# Build command
CMD="xcrun simctl spawn $UDID log stream --level $LEVEL"
if [ -n "$PREDICATE" ]; then
    CMD="$CMD --predicate '$PREDICATE'"
fi

echo "Capturing logs for ${TIMEOUT}s..." >&2
if [ -n "$PREDICATE" ]; then
    echo "Filter: $PREDICATE" >&2
fi

# Run with timeout
eval timeout "${TIMEOUT}" $CMD 2>/dev/null || true
