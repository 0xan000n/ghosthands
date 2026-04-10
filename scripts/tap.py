#!/usr/bin/env python3
"""GhostHands: Touch automation for iOS Simulator via idb.

No mouse movement. No cursor hijacking. Direct touch injection via XPC.

Usage:
    tap.py tap <x_pct> <y_pct>            - Tap at percentage coordinates (0-100)
    tap.py tap-point <x> <y>              - Tap at exact point coordinates
    tap.py tap-label <label>              - Tap element by accessibility label
    tap.py swipe <direction>              - Swipe up/down/left/right
    tap.py swipe-point <x1> <y1> <x2> <y2> - Swipe between exact points
    tap.py type <text>                    - Type text
    tap.py key <keycode>                  - Press key by code
    tap.py button <name>                  - Press hardware button (HOME/LOCK/SIRI)
    tap.py describe                       - Dump accessibility tree (all elements)
    tap.py describe-point <x> <y>         - What element is at this point?
    tap.py find <label>                   - Find element by label, return center coords
    tap.py home                           - Press home button

Percentage coordinates (0-100) map to the simulator's point coordinate space.
"""

import json
import subprocess
import sys


def get_udid():
    """Get the UDID of the booted simulator."""
    result = subprocess.run(
        ["xcrun", "simctl", "list", "devices", "booted", "--json"],
        capture_output=True, text=True
    )
    data = json.loads(result.stdout)
    for runtime, devs in data.get("devices", {}).items():
        for d in devs:
            if d["state"] == "Booted":
                return d["udid"]
    return None


def get_screen_size(udid):
    """Get screen size in points."""
    result = subprocess.run(
        ["idb", "describe", "--udid", udid],
        capture_output=True, text=True
    )
    # Parse ScreenDimensions from output
    output = result.stdout
    # Extract width_points and height_points
    import re
    m = re.search(r"width_points=(\d+), height_points=(\d+)", output)
    if m:
        return int(m.group(1)), int(m.group(2))
    # Fallback: common iPhone sizes
    return 402, 874


def idb_cmd(args, udid=None):
    """Run an idb command."""
    cmd = ["idb"] + args
    if udid:
        cmd += ["--udid", udid]
    result = subprocess.run(cmd, capture_output=True, text=True)
    return result.stdout.strip(), result.stderr.strip(), result.returncode


def pct_to_points(x_pct, y_pct, width, height):
    """Convert percentage to point coordinates."""
    return int(x_pct / 100.0 * width), int(y_pct / 100.0 * height)


def describe_all(udid):
    """Get all accessibility elements."""
    stdout, _, _ = idb_cmd(["ui", "describe-all"], udid)
    try:
        return json.loads(stdout)
    except json.JSONDecodeError:
        return []


def find_element(udid, label):
    """Find element by accessibility label (case-insensitive).

    Three-pass strategy:
    1. Exact match in describe-all (fast, covers most elements)
    2. Partial/substring match in describe-all
    3. Grid scan with describe-point for hidden elements (tab bars, toolbars,
       sheets) that describe-all doesn't return. Scans edge regions densely
       and deduplicates by frame to avoid redundant probes.
    """
    elements = describe_all(udid)
    label_lower = label.lower()

    # Pass 1: exact match
    for el in elements:
        el_label = el.get("AXLabel", "") or ""
        if el_label.lower() == label_lower:
            return el

    # Pass 2: substring match
    for el in elements:
        el_label = el.get("AXLabel", "") or ""
        if label_lower in el_label.lower():
            return el

    # Pass 3: grid scan for hidden elements (tab bars, toolbars, nav bars, sheets)
    w, h = get_screen_size(udid)

    # Scan regions where hidden elements live:
    #   - Top nav/toolbar: y = 6-12% of screen
    #   - Bottom tab bar: y = 90-96% of screen
    #   - Sheet/modal buttons: y = 45-55% (dialogs often center vertically)
    scan_rows = [int(h * p) for p in (0.06, 0.08, 0.10, 0.12, 0.90, 0.92, 0.94, 0.96)]
    # Dense horizontal coverage: every ~12% across the screen
    scan_cols = [int(w * p) for p in (0.08, 0.20, 0.32, 0.44, 0.56, 0.68, 0.80, 0.92)]

    # Track seen frames to skip duplicate probes hitting the same element
    seen_frames = set()

    for y in scan_rows:
        for x in scan_cols:
            stdout, _, _ = idb_cmd(["ui", "describe-point", str(x), str(y)], udid)
            try:
                el = json.loads(stdout)
                el_label = el.get("AXLabel", "") or ""
                if not el_label:
                    continue

                # Deduplicate by frame to avoid re-checking the same element
                f = el.get("frame", {})
                frame_key = (round(f.get("x", 0)), round(f.get("y", 0)),
                             round(f.get("width", 0)), round(f.get("height", 0)))
                if frame_key in seen_frames:
                    continue
                seen_frames.add(frame_key)

                if el_label.lower() == label_lower:
                    return el
            except json.JSONDecodeError:
                continue

    return None


def element_center(el):
    """Get center point of an element."""
    f = el["frame"]
    return f["x"] + f["width"] / 2, f["y"] + f["height"] / 2


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(1)

    action = sys.argv[1]
    udid = get_udid()
    if not udid:
        print('{"error": "No booted simulator found"}', file=sys.stderr)
        sys.exit(1)

    # Ensure idb is connected
    subprocess.run(["idb", "connect", udid], capture_output=True)

    if action == "tap":
        if len(sys.argv) < 4:
            print("Usage: tap.py tap <x_pct> <y_pct>", file=sys.stderr)
            sys.exit(1)
        w, h = get_screen_size(udid)
        x, y = pct_to_points(float(sys.argv[2]), float(sys.argv[3]), w, h)
        idb_cmd(["ui", "tap", str(x), str(y)], udid)
        print(f'{{"action": "tap", "x": {x}, "y": {y}, "x_pct": {sys.argv[2]}, "y_pct": {sys.argv[3]}}}')

    elif action == "tap-point":
        if len(sys.argv) < 4:
            print("Usage: tap.py tap-point <x> <y>", file=sys.stderr)
            sys.exit(1)
        x, y = int(float(sys.argv[2])), int(float(sys.argv[3]))
        idb_cmd(["ui", "tap", str(x), str(y)], udid)
        print(f'{{"action": "tap-point", "x": {x}, "y": {y}}}')

    elif action == "tap-label":
        if len(sys.argv) < 3:
            print("Usage: tap.py tap-label <label>", file=sys.stderr)
            sys.exit(1)
        label = " ".join(sys.argv[2:])
        el = find_element(udid, label)
        if not el:
            print(f'{{"error": "Element not found", "label": "{label}"}}')
            # Show available labels to help
            elements = describe_all(udid)
            labels = [e.get("AXLabel", "") for e in elements if e.get("AXLabel")]
            print(f"Available labels: {json.dumps(labels)}", file=sys.stderr)
            sys.exit(1)
        cx, cy = element_center(el)
        idb_cmd(["ui", "tap", str(int(cx)), str(int(cy))], udid)
        el_label = el.get("AXLabel", "")
        print(f'{{"action": "tap-label", "label": "{el_label}", "x": {cx:.0f}, "y": {cy:.0f}}}')

    elif action == "swipe":
        direction = sys.argv[2] if len(sys.argv) > 2 else "up"
        w, h = get_screen_size(udid)
        cx, cy = w // 2, h // 2
        dist = min(w, h) // 3
        offsets = {
            "up": (0, -dist), "down": (0, dist),
            "left": (-dist, 0), "right": (dist, 0),
        }
        if direction not in offsets:
            print(f"Unknown direction: {direction}. Use up/down/left/right.", file=sys.stderr)
            sys.exit(1)
        dx, dy = offsets[direction]
        idb_cmd(["ui", "swipe", str(cx), str(cy), str(cx + dx), str(cy + dy)], udid)
        print(f'{{"action": "swipe", "direction": "{direction}"}}')

    elif action == "swipe-point":
        if len(sys.argv) < 6:
            print("Usage: tap.py swipe-point <x1> <y1> <x2> <y2>", file=sys.stderr)
            sys.exit(1)
        x1, y1, x2, y2 = [int(float(a)) for a in sys.argv[2:6]]
        idb_cmd(["ui", "swipe", str(x1), str(y1), str(x2), str(y2)], udid)
        print(f'{{"action": "swipe-point", "from": [{x1},{y1}], "to": [{x2},{y2}]}}')

    elif action == "type":
        if len(sys.argv) < 3:
            print("Usage: tap.py type <text>", file=sys.stderr)
            sys.exit(1)
        text = " ".join(sys.argv[2:])
        idb_cmd(["ui", "text", text], udid)
        print(f'{{"action": "type", "text": "{text}"}}')

    elif action == "key":
        if len(sys.argv) < 3:
            print("Usage: tap.py key <keycode>", file=sys.stderr)
            sys.exit(1)
        idb_cmd(["ui", "key", sys.argv[2]], udid)
        print(f'{{"action": "key", "keycode": {sys.argv[2]}}}')

    elif action == "button":
        if len(sys.argv) < 3:
            print("Usage: tap.py button <HOME|LOCK|SIRI|APPLE_PAY|SIDE_BUTTON>", file=sys.stderr)
            sys.exit(1)
        idb_cmd(["ui", "button", sys.argv[2].upper()], udid)
        print(f'{{"action": "button", "button": "{sys.argv[2].upper()}"}}')

    elif action == "home":
        idb_cmd(["ui", "button", "HOME"], udid)
        print('{"action": "home"}')

    elif action == "describe":
        elements = describe_all(udid)
        # Pretty print with just the useful fields
        for el in elements:
            label = el.get("AXLabel", "") or ""
            value = el.get("AXValue", "") or ""
            role = el.get("role", "")
            f = el["frame"]
            txt = label or value
            if txt or role in ("AXButton", "AXTextField", "AXImage"):
                cx, cy = f["x"] + f["width"] / 2, f["y"] + f["height"] / 2
                print(f'  {role}: "{txt}" center=({cx:.0f},{cy:.0f}) frame=({f["x"]:.0f},{f["y"]:.0f},{f["width"]:.0f}x{f["height"]:.0f})')

    elif action == "describe-point":
        if len(sys.argv) < 4:
            print("Usage: tap.py describe-point <x> <y>", file=sys.stderr)
            sys.exit(1)
        stdout, _, _ = idb_cmd(["ui", "describe-point", sys.argv[2], sys.argv[3]], udid)
        try:
            el = json.loads(stdout)
            label = el.get("AXLabel", "")
            role = el.get("role", "")
            print(f'{{"role": "{role}", "label": "{label}", "frame": {json.dumps(el.get("frame", {}))}}}')
        except json.JSONDecodeError:
            print(stdout)

    elif action == "find":
        if len(sys.argv) < 3:
            print("Usage: tap.py find <label>", file=sys.stderr)
            sys.exit(1)
        label = " ".join(sys.argv[2:])
        el = find_element(udid, label)
        if el:
            cx, cy = element_center(el)
            f = el["frame"]
            el_label = el.get("AXLabel", "")
            print(f'{{"found": true, "label": "{el_label}", "role": "{el.get("role","")}", "center_x": {cx:.0f}, "center_y": {cy:.0f}, "frame": {json.dumps(f)}}}')
        else:
            elements = describe_all(udid)
            labels = sorted(set(e.get("AXLabel", "") for e in elements if e.get("AXLabel")))
            print(f'{{"found": false, "label": "{label}", "available_labels": {json.dumps(labels)}}}')

    else:
        print(f"Unknown action: {action}", file=sys.stderr)
        print(__doc__)
        sys.exit(1)


if __name__ == "__main__":
    main()
