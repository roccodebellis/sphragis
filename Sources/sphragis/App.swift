import AppKit

final class App: NSObject, NSApplicationDelegate {
	enum Mode {
		case stay(intro: Bool)
		case preview(Intro)
	}

	private let config: Config
	private let mode: Mode

	init(_ config: Config, _ mode: Mode) {
		self.config = config
		self.mode = mode
	}

	private struct MenuMark {
		let screen: NSScreen
		let window: PlainWindow
		let shape: CAShapeLayer
		let highlight: CALayer
	}

	private var covers: [PlainWindow] = []
	private var marks: [MenuMark] = []
	private var intros: [(window: PlainWindow, layer: IntroLayer)] = []
	private var seconds = 0.0
	private var link: CADisplayLink?
	private var start = 0.0
	private var deadline: Timer?
	private var menuTimer: Timer?
	private var visibilityTimer: Timer?
	private var menuSeen = Date()
	private var presentation: NSKeyValueObservation?

	func applicationDidFinishLaunching(_ notification: Notification) {
		switch mode {
		case .preview(let intro):
			play(intro)
			if intros.isEmpty { NSApp.terminate(nil) } // "none", or Reduce Motion is on
		case .stay(let intro):
			rebuild()
			observe()
			if intro, isOnConsole { play(.login) }
		}
	}

	private func observe() {
		NotificationCenter.default.addObserver(self, selector: #selector(screensChanged),
			name: NSApplication.didChangeScreenParametersNotification, object: nil)

		let workspace = NSWorkspace.shared.notificationCenter
		workspace.addObserver(self, selector: #selector(sessionLeft), name: NSWorkspace.sessionDidResignActiveNotification, object: nil)
		workspace.addObserver(self, selector: #selector(screensChanged), name: NSWorkspace.sessionDidBecomeActiveNotification, object: nil)
		workspace.addObserver(self, selector: #selector(menuBarMayHaveChanged), name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
		workspace.addObserver(self, selector: #selector(menuBarMayHaveChanged), name: NSWorkspace.didActivateApplicationNotification, object: nil)
		presentation = NSApp.observe(\.currentSystemPresentationOptions) { [weak self] _, _ in self?.menuBarMayHaveChanged() }

		// macOS does not document these three, and any local process can post them. So they are
		// only hints: the worst a false one can do is play the short unlock animation.
		for (name, action) in [
			("com.apple.screenIsUnlocked", #selector(unlocked)),
			("com.apple.HIToolbox.beginMenuTrackingNotification", #selector(menuOpened)),
			("com.apple.HIToolbox.endMenuTrackingNotification", #selector(menuClosed)),
		] {
			DistributedNotificationCenter.default().addObserver(self, selector: action, name: .init(name),
				object: nil, suspensionBehavior: .deliverImmediately)
		}
	}

	/// False while another user's session is on the screen (fast user switching).
	private var isOnConsole: Bool {
		(CGSessionCopyCurrentDictionary() as? [String: Any])?[kCGSessionOnConsoleKey as String] as? Bool ?? false
	}

	@objc private func unlocked() {
		menuBarMayHaveChanged()
		if isOnConsole { play(.unlock) }
	}

	@objc private func sessionLeft() {
		finish()
		menuClosed()
	}

	@objc private func screensChanged() {
		finish()
		rebuild()
	}

	// MARK: Desktop and menu bar

	private func rebuild() {
		menuClosed()
		(covers + marks.map(\.window)).forEach { $0.close() }
		// The lock screen shows the real wallpaper. This hides it on the desktop, below icons and windows.
		covers = NSScreen.screens.map { screen in
			let window = PlainWindow(screen.frame, title: "Sphragis desktop", level: Int(CGWindowLevelForKey(.desktopWindow)) + 1)
			window.backgroundColor = NSColor(cgColor: config.desktop)
			window.isOpaque = true
			window.orderFrontRegardless()
			return window
		}
		marks = NSScreen.screens.compactMap(menuMark)
		menuBarMayHaveChanged()
	}

	private func menuMark(on screen: NSScreen) -> MenuMark? {
		let g = Geometry(config, screen)
		guard g.barHeight > 0 else { return nil }
		let frame = g.patch.offsetBy(dx: screen.frame.minX, dy: screen.frame.minY)
		// One level above the menu bar, below its menus. Clicks reach the real Apple menu.
		let window = PlainWindow(frame, title: "Sphragis menu", level: Int(CGWindowLevelForKey(.mainMenuWindow)) + 1)
		// The menu bar is transparent, so what it shows behind the logo is the colour of the desktop.
		window.backgroundColor = NSColor(cgColor: config.desktop)
		window.isOpaque = true
		let shape = CAShapeLayer()
		shape.contentsScale = screen.backingScaleFactor
		shape.fillColor = config.color
		shape.path = config.mark.path(in: g.menu.offsetBy(dx: -g.patch.minX, dy: -g.patch.minY))
		let highlight = CALayer()
		highlight.frame = g.highlight
		highlight.backgroundColor = CGColor(gray: 1, alpha: 0.15)
		highlight.isHidden = true
		let root = CALayer()
		root.addSublayer(highlight)
		root.addSublayer(shape)
		window.host(root)
		return MenuMark(screen: screen, window: window, shape: shape, highlight: highlight)
	}

	@objc private func menuBarMayHaveChanged() {
		updateVisibility()
		// The menu bar slides in and out, and is not there yet right after an unlock: follow it until it
		// has settled, or the Apple logo stays uncovered in the meantime.
		visibilityTimer?.invalidate()
		let end = Date().addingTimeInterval(1)
		let timer = Timer(timeInterval: 1 / 30, repeats: true) { [weak self] timer in
			self?.updateVisibility()
			if Date() > end { timer.invalidate() }
		}
		RunLoop.main.add(timer, forMode: .common)
		visibilityTimer = timer
	}

	private func updateVisibility() {
		for mark in marks {
			let visible = MenuBar.isVisible(on: mark.screen)
			if visible, !mark.window.isVisible { mark.window.orderFrontRegardless() }
			if !visible, mark.window.isVisible { mark.window.orderOut(nil) }
		}
	}

	// MARK: Apple menu highlight

	@objc private func menuOpened() {
		menuTimer?.invalidate()
		menuSeen = Date()
		// Sliding along the bar switches menu without a new notification, so keep looking while one is open.
		let timer = Timer(timeInterval: 1 / 30, repeats: true) { [weak self] _ in self?.updateHighlight() }
		RunLoop.main.add(timer, forMode: .common)
		menuTimer = timer
		updateHighlight()
	}

	@objc private func menuClosed() {
		menuTimer?.invalidate()
		menuTimer = nil
		setHighlight { _ in false }
	}

	private func updateHighlight() {
		let menus = MenuBar.windows(level: .popUpMenuWindow)
		if !menus.isEmpty {
			menuSeen = Date()
		} else if Date().timeIntervalSince(menuSeen) > 1 {
			return menuClosed() // the app quit with its menu open and the closing notification never came
		}
		let top = NSScreen.screens.first?.frame.maxY ?? 0
		setHighlight { mark in
			menus.contains {
				MenuBar.isAppleMenu($0, on: mark.screen.frame, barHeight: mark.window.frame.height, top: top)
			}
		}
	}

	private func setHighlight(_ isOn: (MenuMark) -> Bool) {
		CATransaction.begin()
		CATransaction.setDisableActions(true)
		marks.forEach { $0.highlight.isHidden = !isOn($0) }
		CATransaction.commit()
	}

	// MARK: Intro

	private func play(_ intro: Intro) {
		guard intros.isEmpty, let motion = config.motion(intro),
			!NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
		seconds = motion.seconds
		intros = NSScreen.screens.map { screen in
			let window = PlainWindow(screen.frame, title: "Sphragis intro", level: Int(CGWindowLevelForKey(.screenSaverWindow)))
			let layer = IntroLayer(config, motion, Geometry(config, screen), scale: screen.backingScaleFactor)
			layer.show(at: 0)
			window.host(layer)
			// While the desktop is covered, a click skips the animation instead of landing on
			// something the user cannot see. Without a background, clicks go through.
			window.onClick = { [weak self] in self?.finish() }
			window.ignoresMouseEvents = motion.reveal == nil
			window.orderFrontRegardless()
			return (window, layer)
		}
		guard let view = intros.first?.window.contentView else { return }
		setMarks(hidden: true)
		// The intro leaves the screen even if no frame is ever delivered, and after an unlock within two seconds.
		let limit = intro == .unlock ? min(seconds + 0.5, 2) : seconds + 0.5
		deadline = Timer.scheduledTimer(withTimeInterval: limit, repeats: false) { [weak self] _ in self?.finish() }
		start = 0
		link = view.displayLink(target: self, selector: #selector(tick))
		link!.add(to: .main, forMode: .common)
	}

	@objc private func tick(_ link: CADisplayLink) {
		if start == 0 { start = link.timestamp }
		let t = link.timestamp - start
		if t >= seconds { finish() } else { intros.forEach { $0.layer.show(at: t) } }
	}

	private func finish() {
		link?.invalidate()
		link = nil
		deadline?.invalidate()
		deadline = nil
		setMarks(hidden: false)
		intros.forEach { $0.window.close() }
		intros = []
		if case .preview = mode { NSApp.terminate(nil) }
	}

	private func setMarks(hidden: Bool) {
		CATransaction.begin()
		CATransaction.setDisableActions(true)
		marks.forEach { $0.shape.isHidden = hidden }
		CATransaction.commit()
	}
}
