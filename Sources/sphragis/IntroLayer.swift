import QuartzCore

/// Draws one animation on one screen.
final class IntroLayer: CALayer {
	private let config: Config
	private let motion: Motion
	private let geometry: Geometry
	private let back = CALayer()
	private let outlines: [CAShapeLayer]
	private let outline = CALayer()
	private let clip = CALayer()
	private let fill = CAShapeLayer()

	init(_ config: Config, _ motion: Motion, _ geometry: Geometry, scale: CGFloat) {
		self.config = config
		self.motion = motion
		self.geometry = geometry
		outlines = config.mark.contours(in: geometry.lock).map { path in
			let layer = CAShapeLayer()
			layer.path = path
			layer.fillColor = nil
			layer.strokeColor = config.color
			layer.lineWidth = 1.5
			layer.contentsScale = scale
			return layer
		}
		super.init()
		frame = CGRect(origin: .zero, size: geometry.size)
		back.frame = frame
		back.backgroundColor = config.background
		addSublayer(back)
		outline.anchorPoint = .zero
		outlines.forEach(outline.addSublayer)
		addSublayer(outline)
		clip.masksToBounds = true
		fill.fillColor = config.color
		fill.contentsScale = scale
		clip.addSublayer(fill)
		addSublayer(clip)
	}

	override init(layer: Any) {
		let other = layer as! IntroLayer
		(config, motion, geometry, outlines) = (other.config, other.motion, other.geometry, [])
		super.init(layer: layer)
	}

	required init?(coder: NSCoder) { fatalError("not used") }

	func show(at t: Double) {
		let pose = Pose(motion, at: t)
		CATransaction.begin()
		CATransaction.setDisableActions(true)
		defer { CATransaction.commit() }

		back.opacity = Float(pose.background)
		outlines.forEach { $0.strokeEnd = pose.trace }
		outline.isHidden = pose.trace <= 0 || pose.fill >= 1
		let from = geometry.lock, to = geometry.barHeight > 0 ? geometry.menu : geometry.lock
		func mix(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * pose.travel }
		let mark = CGRect(x: mix(from.minX, to.minX), y: mix(from.minY, to.minY),
			width: mix(from.width, to.width), height: mix(from.height, to.height))

		let k = mark.width / from.width
		outline.setAffineTransform(CGAffineTransform(a: k, b: 0, c: 0, d: k, tx: mark.minX - from.minX * k, ty: mark.minY - from.minY * k))

		let whole = mark.insetBy(dx: -1, dy: -1)
		var shown = whole
		switch motion.fillFrom {
		case .bottom: shown.size.height *= pose.fill
		case .top: shown.size.height *= pose.fill; shown.origin.y = whole.maxY - shown.height
		case .left: shown.size.width *= pose.fill
		case .right: shown.size.width *= pose.fill; shown.origin.x = whole.maxX - shown.width
		}
		clip.frame = shown
		fill.path = config.mark.path(in: mark.offsetBy(dx: -shown.minX, dy: -shown.minY))
		// With no menu bar to travel to, the mark fades out where it is.
		let opacity = Float(geometry.barHeight > 0 ? pose.opacity : pose.opacity * (1 - pose.travel))
		clip.opacity = opacity
		outline.opacity = opacity
	}
}
