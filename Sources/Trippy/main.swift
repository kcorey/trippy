import Cocoa

// MARK: - Seed generation

private func makeSeed() -> UInt64 {
	UInt64(Date().timeIntervalSince1970 * 1_000_000) % 99_999_999 + 1
}

// MARK: - Visual configuration derived from seed

struct Config {
	let seed: UInt64
	let symmetry: Int       // rotational arms: 3–9
	let speed: CGFloat      // animation speed: 0.30–1.00
	let hueBase: CGFloat    // starting hue: 0.0–1.0
	let hueSpread: CGFloat  // hue range across layers: 0.25–1.00
	let layers: Int         // visual depth layers: 5–12
	let mode: Int           // effect mode: 0–4
	let warpAmp: CGFloat    // distortion strength: 0.15–0.50

	init(seed: UInt64) {
		self.seed = seed
		let s = seed
		symmetry  = 3  + Int(s % 7)
		speed     = 0.3 + CGFloat((s / 7)   % 70) / 100
		hueBase   = CGFloat(s % 360)              / 360
		hueSpread = 0.25 + CGFloat((s / 360) % 75) / 100
		layers    = 5  + Int((s / 1000) % 8)
		mode      = Int((s / 5000) % 5)
		warpAmp   = 0.15 + CGFloat((s / 200) % 35) / 100
	}

	static let modeNames = ["Blobs", "Lissajous", "Waves", "Tunnel", "Kaleidoscope"]
	var modeName: String { Config.modeNames[mode] }
}

// MARK: - Helpers

private func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat {
	a + (b - a) * t
}

private func easeInOut(_ t: CGFloat) -> CGFloat {
	t < 0.5 ? 2 * t * t : -1 + (4 - 2 * t) * t
}

// MARK: - Trippy animated view

final class TrippyView: NSView {
	private var t: CGFloat = 0
	private var cfg: Config
	private var nextCfg: Config?
	private var morphProgress: CGFloat = 1.0   // 0 = start of transition, 1 = complete
	private let morphDuration: CGFloat = 2.0
	private var timer: Timer?

	/// Called with the new config whenever a transition begins (for window title updates).
	var onNewSeed: ((Config) -> Void)?

	init(frame: NSRect, config: Config) {
		cfg = config
		super.init(frame: frame)
		let tmr = Timer(timeInterval: 1 / 60.0, repeats: true) { [weak self] _ in
			guard let self else { return }
			// Blend speed during transition for a smooth tempo shift
			let speed = self.nextCfg.map { lerp(self.cfg.speed, $0.speed, self.morphProgress) }
				?? self.cfg.speed
			self.t += 0.016 * speed
			// Advance morph
			if self.morphProgress < 1.0 {
				self.morphProgress = min(1.0, self.morphProgress + 0.016 / self.morphDuration)
				if self.morphProgress >= 1.0, let next = self.nextCfg {
					self.cfg = next
					self.nextCfg = nil
				}
			}
			self.setNeedsDisplay(self.bounds)
		}
		RunLoop.main.add(tmr, forMode: .common)
		timer = tmr
	}

	required init?(coder: NSCoder) { fatalError() }
	deinit { timer?.invalidate() }

	// MARK: First responder (required for keyboard events)

	override var acceptsFirstResponder: Bool { true }

	override func viewDidMoveToWindow() {
		super.viewDidMoveToWindow()
		window?.makeFirstResponder(self)
	}

	// MARK: Interaction

	private func triggerTransition() {
		let seed = makeSeed()
		let next = Config(seed: seed)
		print("✨ New seed \(seed)  mode=\(next.modeName)  sym=\(next.symmetry)  layers=\(next.layers)  speed=\(String(format: "%.2f", next.speed))")
		nextCfg = next
		morphProgress = 0.0
		onNewSeed?(next)
	}

	override func mouseDown(with event: NSEvent) { triggerTransition() }
	override func rightMouseDown(with event: NSEvent) { triggerTransition() }
	override func keyDown(with event: NSEvent) { triggerTransition() }

	// MARK: Drawing

	override func draw(_ dirtyRect: NSRect) {
		guard let ctx = NSGraphicsContext.current?.cgContext else { return }
		ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
		ctx.fill(bounds)
		ctx.setBlendMode(.plusLighter)

		if let next = nextCfg, morphProgress < 1.0 {
			let ease = easeInOut(morphProgress)
			drawConfig(cfg,  alphaMult: 1.0 - ease, ctx: ctx)
			drawConfig(next, alphaMult: ease,        ctx: ctx)
		} else {
			drawConfig(cfg, alphaMult: 1.0, ctx: ctx)
		}
	}

	private func drawConfig(_ config: Config, alphaMult: CGFloat, ctx: CGContext) {
		let w = bounds.width, h = bounds.height
		let cx = w / 2, cy = h / 2
		switch config.mode {
		case 0: drawBlobs(ctx, cx, cy, w, h, cfg: config, am: alphaMult)
		case 1: drawLissajous(ctx, cx, cy, w, h, cfg: config, am: alphaMult)
		case 2: drawWaves(ctx, cx, cy, w, h, cfg: config, am: alphaMult)
		case 3: drawTunnel(ctx, cx, cy, w, h, cfg: config, am: alphaMult)
		default: drawKaleidoscope(ctx, cx, cy, w, h, cfg: config, am: alphaMult)
		}
	}

	/// Build a color from a hue offset relative to the given config's base hue.
	private func hue(_ config: Config, _ offset: CGFloat, alpha: CGFloat, am: CGFloat) -> CGColor {
		var h = (config.hueBase + offset).truncatingRemainder(dividingBy: 1)
		if h < 0 { h += 1 }
		return NSColor(hue: h, saturation: 1, brightness: 1, alpha: alpha * am).cgColor
	}

	// MARK: Mode 0 – Morphing Blobs

	private func drawBlobs(_ ctx: CGContext, _ cx: CGFloat, _ cy: CGFloat,
	                        _ w: CGFloat, _ h: CGFloat, cfg: Config, am: CGFloat) {
		let maxR = min(w, h) * 0.45
		for i in 0..<cfg.layers {
			let f   = CGFloat(i) / CGFloat(cfg.layers - 1)
			let rot = t * (i % 2 == 0 ? 1 : -1) * 0.4 + f * .pi * 0.7
			let r   = maxR * (1 - f * 0.65)
			let ho  = f * cfg.hueSpread + t * 0.08
			let path = blobPath(cx, cy, r, rot, f, cfg: cfg)

			ctx.addPath(path)
			ctx.setStrokeColor(hue(cfg, ho, alpha: 0.07, am: am))
			ctx.setLineWidth(10); ctx.strokePath()

			ctx.addPath(path)
			ctx.setFillColor(hue(cfg, ho, alpha: 0.18, am: am))
			ctx.fillPath()

			ctx.addPath(path)
			ctx.setStrokeColor(hue(cfg, ho + 0.08, alpha: 0.25, am: am))
			ctx.setLineWidth(1); ctx.strokePath()
		}
	}

	private func blobPath(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat,
	                       _ rot: CGFloat, _ phase: CGFloat, cfg: Config) -> CGPath {
		let path = CGMutablePath()
		let n = 90
		let sym = CGFloat(cfg.symmetry)
		for i in 0...n {
			let a  = CGFloat(i) / CGFloat(n) * 2 * .pi
			let dr = r * 0.18 * sin(a * sym      + t * 1.8 + phase * 3.1)
			       + r * 0.09 * sin(a * (sym + 2) - t * 2.3 + phase * 1.7)
			       + r * 0.05 * sin(a * sym * 2   + t * 3.2)
			let rr  = max(1, r + dr)
			let ell = 0.75 + 0.25 * sin(t * 0.6 + phase * 2.1)
			let x   = cx + cos(a + rot) * rr
			let y   = cy + sin(a + rot) * rr * ell
			i == 0 ? path.move(to: .init(x: x, y: y)) : path.addLine(to: .init(x: x, y: y))
		}
		path.closeSubpath()
		return path
	}

	// MARK: Mode 1 – Lissajous curves

	private func drawLissajous(_ ctx: CGContext, _ cx: CGFloat, _ cy: CGFloat,
	                            _ w: CGFloat, _ h: CGFloat, cfg: Config, am: CGFloat) {
		let rx = w * 0.44, ry = h * 0.44
		for i in 0..<cfg.layers {
			let f     = CGFloat(i) / CGFloat(cfg.layers - 1)
			let a     = CGFloat(cfg.symmetry) + f * 0.5 + sin(t * 0.11 + f * 1.3) * 0.4
			let b     = CGFloat(cfg.symmetry - 1) + f * 0.5 + cos(t * 0.13 + f * 1.1) * 0.4
			let delta = f * .pi * 2 + t * 0.22
			let path  = CGMutablePath()
			let steps = 700
			for j in 0...steps {
				let s = CGFloat(j) / CGFloat(steps) * 6 * .pi
				let x = cx + rx * sin(a * s + delta)
				let y = cy + ry * sin(b * s)
				j == 0 ? path.move(to: .init(x: x, y: y)) : path.addLine(to: .init(x: x, y: y))
			}
			ctx.addPath(path)
			ctx.setStrokeColor(hue(cfg, f * cfg.hueSpread + t * 0.07, alpha: 0.06, am: am))
			ctx.setLineWidth(6); ctx.strokePath()

			ctx.addPath(path)
			ctx.setStrokeColor(hue(cfg, f * cfg.hueSpread + t * 0.07, alpha: 0.28, am: am))
			ctx.setLineWidth(1); ctx.strokePath()
		}
	}

	// MARK: Mode 2 – Wave interference

	private func drawWaves(_ ctx: CGContext, _ cx: CGFloat, _ cy: CGFloat,
	                        _ w: CGFloat, _ h: CGFloat, cfg: Config, am: CGFloat) {
		let lines = 45
		let amp   = h * cfg.warpAmp
		for i in 0..<cfg.layers {
			let f = CGFloat(i) / CGFloat(cfg.layers - 1)
			ctx.setStrokeColor(hue(cfg, f * cfg.hueSpread + t * 0.06, alpha: 0.20, am: am))
			ctx.setLineWidth(1.1)
			for line in 0..<lines {
				let lf   = CGFloat(line) / CGFloat(lines - 1)
				let y0   = lf * h
				let off  = f * 2 * .pi + lf * .pi * 1.5
				let path = CGMutablePath()
				let steps = 100
				for j in 0...steps {
					let x  = CGFloat(j) / CGFloat(steps) * w
					let nx = (x / w - 0.5) * .pi * 8
					let dy = amp        * sin(nx      + t * 1.7  + off)
					       + amp * 0.5  * sin(nx * 2  - t * 2.2  + off * 1.4)
					       + amp * 0.25 * sin(nx * 4  + t * 0.9  + off * 0.8)
					j == 0 ? path.move(to: .init(x: x, y: y0 + dy))
					       : path.addLine(to: .init(x: x, y: y0 + dy))
				}
				ctx.addPath(path); ctx.strokePath()
			}
		}
	}

	// MARK: Mode 3 – Spinning tunnel

	private func drawTunnel(_ ctx: CGContext, _ cx: CGFloat, _ cy: CGFloat,
	                         _ w: CGFloat, _ h: CGFloat, cfg: Config, am: CGFloat) {
		let maxR  = min(w, h) * 0.65
		let depth = 30
		for d in stride(from: depth, through: 1, by: -1) {
			let f     = CGFloat(d) / CGFloat(depth)
			let r     = maxR * f
			let twist = t * 2.0 - f * CGFloat(cfg.symmetry) * 0.5
			let ho    = (1 - f) * cfg.hueSpread + t * 0.10
			let path  = CGMutablePath()
			for j in 0...cfg.symmetry {
				let a = CGFloat(j) / CGFloat(cfg.symmetry) * 2 * .pi + twist
				j == 0 ? path.move(to: .init(x: cx + cos(a) * r, y: cy + sin(a) * r))
				       : path.addLine(to: .init(x: cx + cos(a) * r, y: cy + sin(a) * r))
			}
			path.closeSubpath()
			ctx.addPath(path)
			ctx.setFillColor(hue(cfg, ho, alpha: f * 0.16, am: am)); ctx.fillPath()
			ctx.addPath(path)
			ctx.setStrokeColor(hue(cfg, ho + 0.05, alpha: f * 0.35, am: am))
			ctx.setLineWidth(0.8); ctx.strokePath()
		}
	}

	// MARK: Mode 4 – Kaleidoscope

	private func drawKaleidoscope(_ ctx: CGContext, _ cx: CGFloat, _ cy: CGFloat,
	                               _ w: CGFloat, _ h: CGFloat, cfg: Config, am: CGFloat) {
		let maxR      = min(w, h) * 0.47
		let sym       = cfg.symmetry
		let slice     = 2 * CGFloat.pi / CGFloat(sym)
		let halfSlice = slice / 2

		for arm in 0..<sym {
			ctx.saveGState()
			ctx.translateBy(x: cx, y: cy)
			ctx.rotate(by: CGFloat(arm) * slice + t * 0.15)
			if arm % 2 == 1 { ctx.scaleBy(x: 1, y: -1) }

			for i in 0..<(cfg.layers / 2 + 2) {
				let f  = CGFloat(i) / CGFloat(cfg.layers)
				let r1 = maxR * f
				let r2 = maxR * min(1, f + 2.0 / CGFloat(cfg.layers))
				let wb = cfg.warpAmp * sin(t * 2.1 + f * .pi * 2.5)
				let ho = f * cfg.hueSpread + CGFloat(arm) * 0.04 + t * 0.10
				let path  = CGMutablePath()
				let steps = 24

				for j in 0...steps {
					let tt = CGFloat(j) / CGFloat(steps)
					let a  = -halfSlice + tt * slice
					let rr = r2 + r2 * wb * sin(tt * .pi * 5 + t)
					j == 0 ? path.move(to: .init(x: cos(a) * rr, y: sin(a) * rr))
					       : path.addLine(to: .init(x: cos(a) * rr, y: sin(a) * rr))
				}
				for j in stride(from: steps, through: 0, by: -1) {
					let tt = CGFloat(j) / CGFloat(steps)
					let a  = -halfSlice + tt * slice
					let rr = max(0, r1 - r1 * abs(wb) * 0.5 * sin(tt * .pi * 5 + t))
					path.addLine(to: .init(x: cos(a) * rr, y: sin(a) * rr))
				}
				path.closeSubpath()
				ctx.addPath(path)
				ctx.setFillColor(hue(cfg, ho, alpha: 0.27, am: am))
				ctx.fillPath()
			}
			ctx.restoreGState()
		}
	}
}

// MARK: - Application

final class AppDelegate: NSObject, NSApplicationDelegate {
	var window: NSWindow!

	func applicationDidFinishLaunching(_ note: Notification) {
		let seed = makeSeed()
		let cfg = Config(seed: seed)
		print("✨ Trippy  seed=\(seed)  mode=\(cfg.modeName)  sym=\(cfg.symmetry)  layers=\(cfg.layers)  speed=\(String(format: "%.2f", cfg.speed))")

		let size   = CGSize(width: 840, height: 630)
		let screen = NSScreen.main?.visibleFrame ?? .init(x: 0, y: 0, width: 1280, height: 800)
		let origin = CGPoint(x: screen.midX - size.width / 2, y: screen.midY - size.height / 2)

		window = NSWindow(
			contentRect: .init(origin: origin, size: size),
			styleMask: [.titled, .closable, .miniaturizable, .resizable],
			backing: .buffered,
			defer: false
		)
		window.title = "✨ Trippy — \(cfg.modeName) (seed \(seed))"
		window.backgroundColor = .black
		window.isMovableByWindowBackground = true

		let view = TrippyView(frame: .init(origin: .zero, size: size), config: cfg)
		view.onNewSeed = { [weak self] next in
			self?.window.title = "✨ Trippy — \(next.modeName) (seed \(next.seed))"
		}
		window.contentView = view
		window.makeKeyAndOrderFront(nil)
		window.makeFirstResponder(view)
		NSApp.activate(ignoringOtherApps: true)
	}

	func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

// MARK: - Entry point

NSApplication.shared.setActivationPolicy(.regular)
let appDelegate = AppDelegate()
NSApplication.shared.delegate = appDelegate
NSApplication.shared.run()
