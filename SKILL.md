---
name: ghosthands
description: "iOS Simulator automation for AI agents. Use when building, running, testing, or visually verifying iOS/macOS apps. Gives you invisible hands to build Xcode projects, take screenshots you can see, tap UI elements by label or coordinate, swipe, type text, navigate screens, stream logs, and run tests — all without opening Xcode and without moving the user's mouse. Trigger on: iOS development, SwiftUI changes, Xcode builds, simulator interaction, UI verification, visual testing, screenshot comparison, app debugging."
metadata:
  author: "0xan000n"
  version: "1.0.0"
compatibility: "macOS 13+, Xcode 15+ (16+ recommended), idb (brew tap facebook/fb && brew install idb-companion && pip3 install fb-idb)"
---

# GhostHands

Invisible hands for your iOS Simulator. Build, see, tap, and iterate — without opening Xcode, without moving the user's mouse.

## Setup

```bash
brew tap facebook/fb && brew install idb-companion
pip3 install fb-idb
```

idb (Facebook's iOS Development Bridge) injects touch events directly into the simulator via XPC. No cursor hijacking.

## The Loop

The core workflow for an AI agent working on any iOS app:

```
1. Edit SwiftUI/UIKit code
2. Build & run           → bash scripts/run.sh -p /path/to/project
3. Read the screenshot   → Read tool on the PNG path returned
4. See a problem?        → Edit code, go to step 2
5. Need another screen?  → python3 scripts/tap.py tap-label "Settings"
6. Verify                → bash scripts/screenshot.sh && Read the PNG
```

You are multimodal. You can SEE screenshots. Use this.

## Commands

### Project Discovery

```bash
bash scripts/context.sh /path/to/project
```

Returns JSON: schemes, targets, configurations, and all available simulators with boot state.

### Build

```bash
bash scripts/build.sh -p /path/to/project                # Auto-detect everything
bash scripts/build.sh -s MyScheme -d <UDID> -c Release   # Explicit
bash scripts/build.sh -p . -q                             # Quiet (errors/warnings only)
```

### Build + Install + Launch + Screenshot

```bash
bash scripts/run.sh -p /path/to/project
```

Does everything: builds, installs on booted simulator, launches, waits, takes screenshot. Returns the screenshot path — **read it to see the app**.

### Screenshot

```bash
bash scripts/screenshot.sh                          # Default: /tmp/ghosthands-screenshot.png
bash scripts/screenshot.sh /tmp/my-screen.png       # Custom path
```

After taking a screenshot, **always read the PNG file** to see what's on screen.

### Touch — Tap by Label

The killer feature. Tap any element by its accessibility label:

```bash
python3 scripts/tap.py tap-label "Settings"          # Tap the Settings button
python3 scripts/tap.py tap-label "Save"              # Tap Save
python3 scripts/tap.py tap-label "Tab Bar"           # Works on any labeled element
```

No mouse movement. No cursor hijacking. Direct touch injection.

If the element isn't found, the script prints all available labels so you can pick the right one.

### Touch — Tap by Coordinate

Use percentage coordinates (0-100) when you know roughly where something is:

```bash
python3 scripts/tap.py tap 50 50                     # Center of screen
python3 scripts/tap.py tap 10 93                     # First tab bar item
python3 scripts/tap.py tap 90 8                      # Top-right button
```

Or exact point coordinates (from accessibility frames or screenshots):

```bash
python3 scripts/tap.py tap-point 200 822             # Exact point
```

### Touch — Swipe, Scroll, Navigate

```bash
python3 scripts/tap.py swipe up                      # Scroll content down
python3 scripts/tap.py swipe down                    # Scroll content up
python3 scripts/tap.py swipe left                    # Next page
python3 scripts/tap.py swipe right                   # Previous page
python3 scripts/tap.py home                          # Home button
```

### Touch — Text Input

```bash
python3 scripts/tap.py type "hello world"            # Type text into focused field
python3 scripts/tap.py key 4                         # Press key by keycode
python3 scripts/tap.py button HOME                   # Hardware button (HOME/LOCK/SIRI)
```

### Accessibility Inspection

See what's on screen without a screenshot:

```bash
python3 scripts/tap.py describe                      # List all elements with labels and positions
python3 scripts/tap.py describe-point 200 400        # What element is at this coordinate?
python3 scripts/tap.py find "Login"                  # Find element, return its center coords
```

### Simulator Management

```bash
bash scripts/simulator.sh list                       # All simulators
bash scripts/simulator.sh booted                     # Currently running
bash scripts/simulator.sh boot "iPhone 17 Pro"       # Boot by name
bash scripts/simulator.sh shutdown all               # Shutdown all
bash scripts/simulator.sh erase "iPhone 16"          # Factory reset
bash scripts/simulator.sh install /path/to/App.app   # Install app
bash scripts/simulator.sh launch com.example.myapp   # Launch by bundle ID
bash scripts/simulator.sh terminate com.example.myapp
bash scripts/simulator.sh openurl "myapp://settings" # Deep link
bash scripts/simulator.sh statusbar                  # Clean status bar (9:41, full battery)
```

### Log Streaming

```bash
bash scripts/log.sh -p MyApp -t 5                    # 5s of logs from process "MyApp"
bash scripts/log.sh -s com.example.myapp -t 3        # Filter by subsystem
bash scripts/log.sh -l error -t 10                   # Errors only, 10 seconds
```

### Test Runner

```bash
bash scripts/test.sh -p /path/to/project             # All tests
bash scripts/test.sh -s MyScheme -t MyAppTests        # Specific target
```

## Coordinate Guide

When using percentage-based tap (0-100):

```
  0%                                              100%
   ┌──────────────────────────────────────────────┐ 0%
   │  Status bar                                  │ 5%
   │  Nav bar / title                             │ 12%
   │                                              │
   │                                              │
   │              Content area                    │ 50%
   │                                              │
   │                                              │
   │                                              │ 88%
   │  Tab bar                                     │ 93%
   │  Home indicator                              │ 100%
   └──────────────────────────────────────────────┘
```

## Workflow: Visual UI Iteration

```
1. Read the current SwiftUI view code
2. Make your edit
3. bash scripts/run.sh -p /path/to/project
4. Read the screenshot PNG
5. Wrong?  → Fix code, go to 3
6. Need to check another screen?
   → python3 scripts/tap.py tap-label "Profile"
   → bash scripts/screenshot.sh
   → Read the screenshot
```

## Workflow: Debug a Visual Bug

```
1. bash scripts/run.sh -p /path/to/project
2. Read screenshot — identify the issue
3. Navigate: python3 scripts/tap.py tap-label "Settings"
4. bash scripts/screenshot.sh — confirm you're on the right screen
5. python3 scripts/tap.py describe — inspect accessibility tree
6. Read the view code, fix it
7. bash scripts/run.sh — rebuild and verify
8. bash scripts/log.sh -l error -t 3 — check for runtime errors
```

## Tips

- **Always read screenshots** after taking them. You're multimodal.
- **tap-label** is your best friend. Use it before guessing coordinates.
- **describe** dumps the full accessibility tree. Use it when you don't know what's on screen.
- **find** locates an element and returns its center coords without tapping.
- Build artifacts persist at `/tmp/ghosthands-build/` for incremental builds.
- **Deep links** (`simulator.sh openurl`) skip multi-screen navigation.
- **statusbar** gives clean 9:41 / full battery for consistent screenshots.
