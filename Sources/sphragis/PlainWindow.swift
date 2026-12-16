import AppKit

/// A borderless window on every Space that never takes focus and, by default, lets every click through.
final class PlainWindow: NSWindow {
	var onClick: (() -> Void)?

	init(_ frame: CGRect, title: String, level: Int) {
		super.init(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
		isReleasedWhenClosed = false
		self.title = title
		self.level = NSWindow.Level(rawValue: level)
		collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
		backgroundColor = .clear
		isOpaque = false
		hasShadow = false
		ignoresMouseEvents = true
		animationBehavior = .none
		setFrame(frame, display: false)
	}

	override var canBecomeKey: Bool { false }
	// AppKit would otherwise push the window below the menu bar.
	override func constrainFrameRect(_ rect: NSRect, to screen: NSScreen?) -> NSRect { rect }

	override func sendEvent(_ event: NSEvent) {
		if event.type == .leftMouseDown || event.type == .rightMouseDown { onClick?() } else { super.sendEvent(event) }
	}

	func host(_ layer: CALayer) {
		let view = NSView(frame: CGRect(origin: .zero, size: frame.size))
		view.layer = CALayer()
		view.wantsLayer = true
		view.layer!.addSublayer(layer)
		contentView = view
	}
}
