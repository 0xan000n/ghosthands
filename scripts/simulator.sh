#!/bin/bash
# GhostHands: Simulator management
# Usage: ./simulator.sh <action> [args]
#   ./simulator.sh list              - List all available simulators
#   ./simulator.sh booted            - Show booted simulators
#   ./simulator.sh boot <name>       - Boot a simulator by name
#   ./simulator.sh shutdown <name|udid|all>  - Shutdown simulator(s)
#   ./simulator.sh erase <name|udid> - Erase simulator contents
#   ./simulator.sh install <app_path> [udid] - Install app on simulator
#   ./simulator.sh launch <bundle_id> [udid] - Launch app
#   ./simulator.sh terminate <bundle_id> [udid] - Terminate app
#   ./simulator.sh openurl <url> [udid]      - Open URL/deep link
#   ./simulator.sh statusbar [udid]  - Clean status bar for screenshots
set -euo pipefail

ACTION="${1:-list}"
shift || true

resolve_udid() {
    local NAME="$1"
    # If it looks like a UDID already, return as-is
    if [[ "$NAME" =~ ^[A-F0-9-]{36}$ ]]; then
        echo "$NAME"
        return
    fi
    # Search by name
    xcrun simctl list devices available --json 2>/dev/null | python3 -c "
import json, sys
name = '$NAME'
data = json.load(sys.stdin)
for runtime, devs in data.get('devices', {}).items():
    for d in devs:
        if d['name'].lower() == name.lower() or name.lower() in d['name'].lower():
            print(d['udid'])
            sys.exit(0)
print('')
"
}

get_booted() {
    xcrun simctl list devices booted --json 2>/dev/null | python3 -c "
import json, sys
data = json.load(sys.stdin)
for runtime, devs in data.get('devices', {}).items():
    for d in devs:
        if d['state'] == 'Booted':
            print(d['udid'])
            sys.exit(0)
print('')
"
}

case "$ACTION" in
    list)
        xcrun simctl list devices available --json 2>/dev/null | python3 -c "
import json, sys
data = json.load(sys.stdin)
for runtime, devs in data.get('devices', {}).items():
    rt = runtime.split('.')[-1].replace('-', ' ')
    for d in devs:
        state = '* ' if d['state'] == 'Booted' else '  '
        print(f\"{state}{d['name']} ({rt}) [{d['udid'][:8]}...] {d['state']}\")
"
        ;;
    booted)
        xcrun simctl list devices booted 2>/dev/null
        ;;
    boot)
        NAME="${1:?Usage: simulator.sh boot <device_name>}"
        UDID=$(resolve_udid "$NAME")
        if [ -z "$UDID" ]; then
            echo "No simulator found matching '$NAME'" >&2
            exit 1
        fi
        echo "Booting $NAME ($UDID)..." >&2
        xcrun simctl boot "$UDID" 2>&1
        # Open Simulator.app so we can see it
        open -a Simulator
        echo '{"action": "boot", "udid": "'"$UDID"'", "name": "'"$NAME"'"}'
        ;;
    shutdown)
        TARGET="${1:?Usage: simulator.sh shutdown <name|udid|all>}"
        if [ "$TARGET" = "all" ]; then
            xcrun simctl shutdown all 2>&1
            echo '{"action": "shutdown", "target": "all"}'
        else
            UDID=$(resolve_udid "$TARGET")
            xcrun simctl shutdown "$UDID" 2>&1
            echo '{"action": "shutdown", "udid": "'"$UDID"'"}'
        fi
        ;;
    erase)
        TARGET="${1:?Usage: simulator.sh erase <name|udid>}"
        UDID=$(resolve_udid "$TARGET")
        xcrun simctl erase "$UDID" 2>&1
        echo '{"action": "erase", "udid": "'"$UDID"'"}'
        ;;
    install)
        APP_PATH="${1:?Usage: simulator.sh install <app_path> [udid]}"
        UDID="${2:-$(get_booted)}"
        xcrun simctl install "$UDID" "$APP_PATH" 2>&1
        echo '{"action": "install", "app": "'"$APP_PATH"'", "udid": "'"$UDID"'"}'
        ;;
    launch)
        BUNDLE_ID="${1:?Usage: simulator.sh launch <bundle_id> [udid]}"
        UDID="${2:-$(get_booted)}"
        xcrun simctl launch "$UDID" "$BUNDLE_ID" 2>&1
        echo '{"action": "launch", "bundle_id": "'"$BUNDLE_ID"'", "udid": "'"$UDID"'"}'
        ;;
    terminate)
        BUNDLE_ID="${1:?Usage: simulator.sh terminate <bundle_id> [udid]}"
        UDID="${2:-$(get_booted)}"
        xcrun simctl terminate "$UDID" "$BUNDLE_ID" 2>&1
        echo '{"action": "terminate", "bundle_id": "'"$BUNDLE_ID"'", "udid": "'"$UDID"'"}'
        ;;
    openurl)
        URL="${1:?Usage: simulator.sh openurl <url> [udid]}"
        UDID="${2:-$(get_booted)}"
        xcrun simctl openurl "$UDID" "$URL" 2>&1
        echo '{"action": "openurl", "url": "'"$URL"'", "udid": "'"$UDID"'"}'
        ;;
    statusbar)
        UDID="${1:-$(get_booted)}"
        xcrun simctl status_bar "$UDID" override \
            --time "9:41" \
            --batteryState charged \
            --batteryLevel 100 \
            --wifiBars 3 \
            --cellularBars 4 2>&1
        echo '{"action": "statusbar", "udid": "'"$UDID"'", "time": "9:41"}'
        ;;
    *)
        echo "Unknown action: $ACTION" >&2
        echo "Actions: list, booted, boot, shutdown, erase, install, launch, terminate, openurl, statusbar" >&2
        exit 1
        ;;
esac
