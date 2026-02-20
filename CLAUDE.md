# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Trippy is a standalone macOS app that displays animated psychedelic visualizations. It is a Swift Package Manager executable with no external dependencies — just Cocoa and Core Graphics.

## Commands

```bash
# Build
swift build

# Run
swift run Trippy

# Run release build
swift build -c release && .build/release/Trippy
```

## Architecture

All logic lives in a single file: `Sources/Trippy/main.swift`

**Key types:**

- `Config` — Deterministic visual parameters derived from a `UInt64` seed. The seed is extracted via modular arithmetic to produce symmetry arms (3–9), speed, hue, layer count, effect mode, and warp amplitude.
- `TrippyView: NSView` — Owns the `CADisplayLink`-driven animation loop (60fps), handles mouse/keyboard input, manages morph transitions between configs, and dispatches to one of five `draw*` methods.
- `AppDelegate` — Creates the 840×630 window, installs the view, and wires a title-update callback.

**Five rendering modes** (selected by `Config.mode`):
| Mode | Name | Description |
|------|------|-------------|
| 0 | Blobs | Morphing sinusoidal shapes |
| 1 | Lissajous | Mathematical Lissajous curves |
| 2 | Waves | Layered wave interference |
| 3 | Tunnel | Spinning perspective tunnel |
| 4 | Kaleidoscope | Symmetrical kaleidoscopic pattern |

**Rendering approach:** Black background + `plusLighter` blend mode on each layer produces bright additive color mixing. Colors use HSB, cycling hue across layers.

**Transitions:** Clicking or pressing any key seeds a new `Config` and begins a 2-second morph. During the morph, both old and new configs are interpolated so shapes and speeds blend smoothly.

## Constraints

- macOS 12.0+ deployment target
- Swift 5.9+
- No external Swift packages — keep it dependency-free
