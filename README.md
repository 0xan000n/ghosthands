# GhostHands

![GhostHands](ghosthands.jpg)

Invisible hands for your iOS Simulator. An [agent skill](https://skills.sh) that gives AI coding agents the ability to build, run, see, and interact with any iOS app — without opening Xcode, without moving your mouse.

## The Problem

AI coding agents can edit SwiftUI code but can't see the result. They work blind — making changes, hoping they're right, moving on. No visual feedback loop.

## The Solution

GhostHands gives agents invisible hands:

1. **Build** any Xcode project from the CLI
2. **Run** it on the iOS Simulator
3. **See** the screen via screenshots (agents are multimodal — they can read PNGs)
4. **Tap** UI elements by accessibility label — `tap-label "Login"`
5. **Navigate** with swipe, scroll, back gesture, deep links
6. **Type** text, press keys, press hardware buttons
7. **Inspect** the accessibility tree to understand what's on screen
8. **Stream** logs and **run** tests

The core loop: **edit code, build, screenshot, see, adjust, repeat.**

No mouse movement. No cursor hijacking. Touch events are injected directly into the simulator process via XPC (powered by [idb](https://github.com/facebook/idb)).

## Install

```bash
npx skills add 0xan000n/ghosthands
```

### Prerequisites

```bash
# Xcode 15+ must be installed (16+ recommended)
brew tap facebook/fb && brew install idb-companion
pip3 install fb-idb
```

## Quick Start

```bash
# Discover project structure
bash scripts/context.sh /path/to/my-ios-app

# Build + install + launch + screenshot
bash scripts/run.sh -p /path/to/my-ios-app

# Tap a button by label (no mouse movement)
python3 scripts/tap.py tap-label "Settings"

# Take a screenshot
bash scripts/screenshot.sh

# See what's on screen (accessibility tree)
python3 scripts/tap.py describe

# Type text
python3 scripts/tap.py type "hello world"

# Swipe
python3 scripts/tap.py swipe up

# Stream logs
bash scripts/log.sh -p MyApp -t 5
```

## How Touch Works

GhostHands uses [idb](https://github.com/facebook/idb) (Facebook's iOS Development Bridge) to inject touch events directly into the simulator process via XPC. Your mouse stays exactly where it is.

The `tap-label` command queries the simulator's accessibility tree, finds the element matching your label, calculates its center point, and sends a tap event — all without any visible cursor movement.

## License

MIT
