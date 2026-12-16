import Foundation

enum Intro: String { case login, unlock }

/// An animation as data: each thing that can happen has a start and an end, in seconds.
struct Motion: Equatable {
	enum Edge: String, CaseIterable { case bottom, top, left, right }
	enum Easing: String, CaseIterable { case smooth, linear }

	var seconds: Double
	var draw: ClosedRange<Double>? // the outline is traced
	var fill: ClosedRange<Double>? // the mark fills up, starting from an edge
	var fillFrom = Edge.bottom
	var appear: ClosedRange<Double>? // the mark fades in
	var travel: ClosedRange<Double>? // the mark moves from its lock position to the menu bar
	var vanish: ClosedRange<Double>? // the mark fades out
	var reveal: ClosedRange<Double>? // login only: the background lifts and shows the desktop
	var easing = Easing.smooth

	static let presets: [String: Motion] = [
		"draw": Motion(seconds: 1.9, draw: 0...0.7, fill: 0.55...1.15, travel: 1.3...1.9, reveal: 1.45...1.85),
		"fill": Motion(seconds: 1.4, fill: 0...0.7, travel: 0.8...1.4, reveal: 0.95...1.35),
		"fly": Motion(seconds: 0.6, travel: 0.05...0.6, reveal: 0.15...0.55),
		"fade": Motion(seconds: 1.2, appear: 0...0.4, vanish: 0.8...1.2, reveal: 0.8...1.2),
	]
}

/// What an animation looks like at one moment: a pure function of time, so the screen, the
/// exported frames and the tests all see the same thing. Every value goes from 0 to 1.
struct Pose: Equatable {
	let trace, fill, travel, opacity, background: Double

	init(_ motion: Motion, at t: Double) {
		func progress(_ window: ClosedRange<Double>?, ifMissing: Double, eased: Bool = true) -> Double {
			guard let w = window else { return ifMissing }
			let x = w.upperBound > w.lowerBound ? min(1, max(0, (t - w.lowerBound) / (w.upperBound - w.lowerBound))) : (t < w.lowerBound ? 0 : 1)
			guard eased, motion.easing == .smooth else { return x }
			return x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2
		}
		trace = progress(motion.draw, ifMissing: 0)
		// With an outline and no filling time, the mark fills at once when the outline is complete.
		fill = progress(motion.fill, ifMissing: motion.draw == nil || trace >= 1 ? 1 : 0)
		travel = progress(motion.travel, ifMissing: 0)
		opacity = progress(motion.appear, ifMissing: 1) * (1 - progress(motion.vanish, ifMissing: 0))
		background = motion.reveal == nil ? 0 : 1 - progress(motion.reveal, ifMissing: 0, eased: false)
	}
}
