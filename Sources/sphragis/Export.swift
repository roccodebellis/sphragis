import AppKit

/// Draws the same layers into files, for the lock picture and for videos. Never replaces a file.
enum Export {
	/// The lock picture, for the main screen or for a size in pixels at 2x.
	static func wallpaper(_ config: Config, to url: URL) throws {
		let screen = NSScreen.screens.first
		let size = screen?.frame.size ?? CGSize(width: 1512, height: 982)
		let geometry = Geometry(config, size: size, barHeight: 33, picture: size)
		try write(to: url, size: size, scale: screen?.backingScaleFactor ?? 2) { ctx in
			ctx.setFillColor(config.background)
			ctx.fill(CGRect(origin: .zero, size: size))
			ctx.addPath(config.mark.path(in: geometry.lock))
			ctx.setFillColor(config.color)
			ctx.fillPath()
		}
	}

	static func frames(_ config: Config, _ motion: Motion, to folder: URL) throws -> Int {
		try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
		guard try FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty else { throw MarkError("\(folder.path) is not empty") }
		let size = CGSize(width: 1512, height: 982)
		let layer = IntroLayer(config, motion, Geometry(config, size: size, barHeight: 33, picture: size), scale: 2)
		let count = Int((motion.seconds * 60).rounded()) + 1
		for i in 0..<count {
			layer.show(at: Double(i) / 60)
			try write(to: folder.appendingPathComponent(String(format: "%04d.png", i)), size: size, scale: 2) { ctx in
				drawDesktop(config, size, in: ctx)
				layer.render(in: ctx)
			}
		}
		return count
	}

	/// The desktop with a plain menu bar, for context. These titles are drawn, not captured.
	private static func drawDesktop(_ config: Config, _ size: CGSize, in ctx: CGContext) {
		ctx.setFillColor(config.desktop)
		ctx.fill(CGRect(origin: .zero, size: size))
		NSGraphicsContext.saveGraphicsState()
		NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
		var x = 53.5
		for (i, title) in ["Finder", "File", "Edit", "View", "Go", "Window", "Help"].enumerated() {
			let text = NSAttributedString(string: title, attributes: [
				.font: NSFont.systemFont(ofSize: 13, weight: i == 0 ? .bold : .regular), .foregroundColor: NSColor.white,
			])
			text.draw(at: CGPoint(x: x, y: size.height - 24.5))
			x += text.size().width + 20
		}
		NSGraphicsContext.restoreGraphicsState()
	}

	private static func write(to url: URL, size: CGSize, scale: CGFloat, _ draw: (CGContext) -> Void) throws {
		let ctx = CGContext(data: nil, width: Int(size.width * scale), height: Int(size.height * scale),
			bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
			bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
		ctx.scaleBy(x: scale, y: scale)
		draw(ctx)
		let png = NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!
		try png.write(to: url, options: .withoutOverwriting)
	}
}
