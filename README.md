# Trippy

A standalone macOS app that displays animated psychedelic visualizations. Each run generates a unique pattern seeded from the current time, producing infinitely varied results.

## Platform

- **macOS 12.0 (Monterey) or later**
- Apple Silicon (arm64) and Intel (x86_64)

No iOS, iPadOS, tvOS, or other platforms — this uses Cocoa and AppKit, which are macOS-only.

## Requirements

- Xcode Command Line Tools or Xcode (for the Swift compiler)
- Swift 5.9+

To check your Swift version:

```bash
swift --version
```

To install the Xcode Command Line Tools if needed:

```bash
xcode-select --install
```

## Installation

Clone the repository:

```bash
git clone <repo-url>
cd trippy
```

No external dependencies — the app uses only Cocoa and Core Graphics from the macOS SDK.

## Building & Running

**Debug build (recommended for development):**

```bash
swift run Trippy
```

**Release build (smoother animation, recommended for everyday use):**

```bash
swift build -c release && .build/release/Trippy
```

## Usage

The app opens an 840×630 window and immediately begins animating. Each launch generates a new random visual configuration.

| Input | Action |
|-------|--------|
| Click | Morph to a new random visualization |
| Any key | Morph to a new random visualization |

Transitions between visualizations take 2 seconds and smoothly interpolate shapes, colors, and speed.

The window title shows the current seed value and effect mode (e.g. `Trippy · 42857391 · Kaleidoscope`).

## Visualization Modes

Each configuration randomly selects one of five rendering modes:

| Mode | Description |
|------|-------------|
| **Blobs** | Morphing sinusoidal shapes |
| **Lissajous** | Mathematical Lissajous curves |
| **Waves** | Layered wave interference patterns |
| **Tunnel** | Spinning perspective tunnel |
| **Kaleidoscope** | Symmetrical kaleidoscopic patterns |

All modes use additive color blending (`plusLighter`) on a black background, producing vivid, glowing colors.

## Architecture

The entire app lives in a single file: `Sources/Trippy/main.swift`

- `Config` — Visual parameters (symmetry, speed, hue, layers, mode, warp) derived deterministically from a `UInt64` seed
- `TrippyView` — `NSView` subclass driving a 60fps `CADisplayLink` animation loop, input handling, and morph transitions
- `AppDelegate` — Window setup and title callback

## License

MIT
