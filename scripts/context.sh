#!/bin/bash
# GhostHands: Discover Xcode project structure
# Usage: ./context.sh [project_dir]
set -euo pipefail

PROJECT_DIR="${1:-.}"
cd "$PROJECT_DIR"

# Find project file
XCODEPROJ=$(find . -maxdepth 2 -name "*.xcodeproj" -not -path "*/.*" | head -1)
if [ -z "$XCODEPROJ" ]; then
    echo '{"error": "No .xcodeproj found in '"$PROJECT_DIR"'"}' >&2
    exit 1
fi

echo "=== Project Discovery ===" >&2

# Get schemes, targets, configurations as JSON
xcodebuild -list -json -project "$XCODEPROJ" 2>/dev/null

echo "" >&2
echo "=== Available Simulators ===" >&2

# List booted and available devices
xcrun simctl list devices available --json 2>/dev/null | python3 -c "
import json, sys
data = json.load(sys.stdin)
devices = []
for runtime, devs in data.get('devices', {}).items():
    rt_name = runtime.split('.')[-1].replace('-', ' ')
    for d in devs:
        devices.append({
            'name': d['name'],
            'udid': d['udid'],
            'state': d['state'],
            'runtime': rt_name
        })
# Sort: booted first, then by name
devices.sort(key=lambda d: (0 if d['state'] == 'Booted' else 1, d['name']))
print(json.dumps({'simulators': devices}, indent=2))
"
