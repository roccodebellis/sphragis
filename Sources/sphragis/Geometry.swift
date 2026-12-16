import AppKit

/// Where things sit on one screen, in points, with the origin at the bottom left.
struct Geometry {
	let size: CGSize
	let barHeight: CGFloat // 0 when the screen shows no menu bar
	let lock: CGRect // the mark in the lock picture
	let menu: CGRect // the mark in the menu bar, centred where the Apple logo was
	let patch: CGRect // the strip of menu bar that hides the Apple logo

	/// `picture` is the size, in points, of the screen the lock picture was made for.
	/// On other screens macOS scales the picture to fill.
	init(_ config: Config, size: CGSize, barHeight: CGFloat, picture: CGSize) {
		self.size = size
		self.barHeight = barHeight
		let k = max(size.width / picture.width, size.height / picture.height)
		let offset = CGPoint(x: (config.lockCenter.x - 0.5) * picture.width, y: (0.5 - config.lockCenter.y) * picture.height)
		lock = config.mark.rect(center: CGPoint(x: size.width / 2 + offset.x * k, y: size.height / 2 + offset.y * k),
			height: config.lockHeight * k, maxWidth: picture.width * 0.8 * k)
		// Measured on macOS 27.2: the logo covers x 21-33.5 and the next menu's highlight starts at 38.5.
		menu = config.mark.rect(center: CGPoint(x: 27.25, y: size.height - barHeight / 2 + 0.5), height: config.menuHeight, maxWidth: 20)
		let left = min(18, floor(menu.minX) - 1), right = min(38.5, max(37, ceil(menu.maxX) + 1))
		patch = CGRect(x: left, y: size.height - barHeight, width: right - left, height: barHeight)
	}

	init(_ config: Config, _ screen: NSScreen) {
		self.init(config, size: screen.frame.size, barHeight: screen.frame.maxY - screen.visibleFrame.maxY,
			picture: NSScreen.screens[0].frame.size)
	}

	/// The slice of grey highlight that the patch hides while the Apple menu is open,
	/// in the patch's own coordinates (measured on a 33 pt menu bar).
	var highlight: CGRect {
		let h = min(23.5, barHeight - 1)
		return CGRect(x: 0, y: (barHeight - h) / 2 + 0.25, width: patch.width, height: h)
	}
}
