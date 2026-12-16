import CoreGraphics
import Foundation

/// Reads the `<path>` elements of an SVG file. Anything it would draw wrong is an error, not a surprise.
final class SVG: NSObject, XMLParserDelegate {
	private var paths: [CGPath] = []
	private var problem: MarkError?
	private var styles: [Style] = [Style()]

	/// What a `<path>` inherits from the elements around it.
	private struct Style {
		var evenOdd = false
		var filled = true
		var stroked = false
		var inDefinition = false

		func applying(_ name: String, _ attributes: [String: String]) -> Style {
			var s = self
			var all = attributes
			for rule in (attributes["style"] ?? "").split(separator: ";") {
				let pair = rule.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
				if pair.count == 2 { all[pair[0]] = pair[1] }
			}
			if let rule = all["fill-rule"] { s.evenOdd = rule == "evenodd" }
			if let fill = all["fill"] { s.filled = fill != "none" }
			if let stroke = all["stroke"] { s.stroked = stroke != "none" }
			if ["defs", "symbol", "pattern", "marker"].contains(name) { s.inDefinition = true }
			return s
		}
	}

	static func mark(at url: URL) throws -> Mark {
		let parser = XMLParser(data: try readSmallFile(url))
		let svg = SVG()
		parser.delegate = svg
		let ok = parser.parse()
		if let problem = svg.problem { throw problem }
		guard ok else { throw MarkError("\(url.lastPathComponent) is not valid SVG") }
		guard !svg.paths.isEmpty else { throw MarkError("\(url.lastPathComponent) has no filled <path>") }
		var flip = CGAffineTransform(scaleX: 1, y: -1) // SVG points y down
		return try Mark(svg.combined().copy(using: &flip)!)
	}

	/// Paths drawn in opposite directions would cancel out where they overlap. Only then are they
	/// normalised, because that also moves the point where each outline starts to be traced.
	private func combined() -> CGPath {
		let areas = paths.map(SVG.direction)
		let mixed = areas.contains { $0 > 0 } && areas.contains { $0 < 0 }
		let all = CGMutablePath()
		paths.forEach { all.addPath(mixed ? $0.normalized(using: .winding) : $0) }
		return all
	}

	/// Positive or negative after the direction of the largest contour: the others are its holes.
	private static func direction(_ path: CGPath) -> CGFloat {
		let side = max(path.boundingBoxOfPath.width, path.boundingBoxOfPath.height)
		return Mark.split(path.flattened(threshold: side / 500)).map(signedArea).max { abs($0) < abs($1) } ?? 0
	}

	private static func signedArea(_ contour: CGPath) -> CGFloat {
		var points: [CGPoint] = []
		contour.applyWithBlock { if $0.pointee.type != .closeSubpath { points.append($0.pointee.points[0]) } }
		return zip(points, points.dropFirst() + points.prefix(1)).reduce(0) { $0 + $1.0.x * $1.1.y - $1.1.x * $1.0.y }
	}

	func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?,
		attributes: [String: String]) {
		do {
			let shapes = ["rect", "circle", "ellipse", "line", "polyline", "polygon", "text", "image", "use", "clipPath", "mask"]
			let style = styles.last!.applying(name, attributes)
			styles.append(style)
			if style.inDefinition { return } // defined, not drawn
			if shapes.contains(name) { throw MarkError("<\(name)> in the SVG is not supported: convert it to a path, or remove it") }
			if attributes["transform"] != nil { throw MarkError("transform on <\(name)> is not supported: export the SVG with flattened paths") }
			guard name == "path" else { return }
			if style.stroked { throw MarkError("the SVG is drawn with strokes: convert them to outlines first") }
			guard style.filled else { return }
			let path = try SVGPath.parse(attributes["d"] ?? "")
			if !path.isEmpty { paths.append(style.evenOdd ? path.normalized(using: .evenOdd) : path) }
		} catch {
			problem = error as? MarkError
			parser.abortParsing()
		}
	}

	func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
		styles.removeLast()
	}
}

/// The whole SVG path grammar: absolute and relative commands, arcs included.
enum SVGPath {
	static func parse(_ d: String) throws -> CGPath {
		let path = CGMutablePath()
		var text = Substring(d)
		var at = CGPoint.zero, start = CGPoint.zero
		var lastCubic: CGPoint?, lastQuad: CGPoint?

		func skip() { text = text.drop { $0 == "," || $0.isWhitespace } }
		func number() throws -> CGFloat {
			skip()
			guard let m = text.prefixMatch(of: #/[+-]?(\d+\.?\d*|\.\d+)([eE][+-]?\d+)?/#), let n = Double(m.output.0)
			else { throw MarkError("a number is missing in the SVG path near \"\(text.prefix(12))\"") }
			guard n.isFinite, abs(n) <= 1_000_000 else { throw MarkError("the number \(m.output.0) in the SVG path is too large") }
			text = text[m.range.upperBound...]
			return n
		}
		func flag() throws -> Bool { // flags may be written with nothing between them
			skip()
			guard let c = text.first, c == "0" || c == "1" else { throw MarkError("bad arc flag in the SVG path") }
			text = text.dropFirst()
			return c == "1"
		}

		var command: Character?
		while true {
			skip()
			guard let next = text.first else { break }
			if next.isLetter {
				command = next
				text = text.dropFirst()
			} else if command == nil || command == "Z" || command == "z" {
				throw MarkError("the SVG path has a number where a command is expected")
			}
			guard let c = command else { break }
			guard !path.isEmpty || c == "M" || c == "m" else { throw MarkError("the SVG path must start with M") }
			let base = c.isLowercase ? at : .zero
			func point() throws -> CGPoint { let x = try number(); return CGPoint(x: base.x + x, y: base.y + (try number())) }
			func mirror(_ p: CGPoint?) -> CGPoint { p.map { CGPoint(x: 2 * at.x - $0.x, y: 2 * at.y - $0.y) } ?? at }
			var cubic: CGPoint?, quad: CGPoint?

			switch c.uppercased() {
			case "M":
				at = try point()
				start = at
				path.move(to: at)
				command = c == "M" ? "L" : "l" // further pairs are lines
			case "L": at = try point(); path.addLine(to: at)
			case "H": at.x = base.x + (try number()); path.addLine(to: at)
			case "V": at.y = base.y + (try number()); path.addLine(to: at)
			case "C":
				let a = try point(), b = try point()
				at = try point(); cubic = b
				path.addCurve(to: at, control1: a, control2: b)
			case "S":
				let a = mirror(lastCubic), b = try point()
				at = try point(); cubic = b
				path.addCurve(to: at, control1: a, control2: b)
			case "Q":
				let a = try point()
				at = try point(); quad = a
				path.addQuadCurve(to: at, control: a)
			case "T":
				let a = mirror(lastQuad)
				at = try point(); quad = a
				path.addQuadCurve(to: at, control: a)
			case "A":
				let rx = abs(try number()), ry = abs(try number()), angle = try number() * .pi / 180
				let large = try flag(), sweep = try flag(), end = try point()
				arc(path, from: at, to: end, rx: rx, ry: ry, angle: angle, large: large, sweep: sweep)
				at = end
			case "Z":
				path.closeSubpath()
				at = start
				path.move(to: at)
			default: throw MarkError("unknown command \(c) in the SVG path")
			}
			lastCubic = cubic
			lastQuad = quad
		}
		return path
	}

	// https://www.w3.org/TR/SVG2/implnote.html#ArcConversionEndpointToCenter
	private static func arc(_ path: CGMutablePath, from p: CGPoint, to q: CGPoint, rx: CGFloat, ry: CGFloat,
		angle: CGFloat, large: Bool, sweep: Bool) {
		guard rx > 0, ry > 0, p != q else { return path.addLine(to: q) }
		let dx = (p.x - q.x) / 2, dy = (p.y - q.y) / 2
		let x = cos(angle) * dx + sin(angle) * dy, y = -sin(angle) * dx + cos(angle) * dy
		let grow = max(1, sqrt(x * x / (rx * rx) + y * y / (ry * ry)))
		let a = rx * grow, b = ry * grow
		let d = a * a * y * y + b * b * x * x
		let k = (large == sweep ? -1 : 1) * sqrt(max(0, (a * a * b * b - d) / d))
		let cx = k * a * y / b, cy = -k * b * x / a
		let from = atan2((y - cy) / b, (x - cx) / a), to = atan2((-y - cy) / b, (-x - cx) / a)
		var delta = to - from
		if sweep, delta < 0 { delta += 2 * .pi }
		if !sweep, delta > 0 { delta -= 2 * .pi }
		let t = CGAffineTransform(translationX: (p.x + q.x) / 2, y: (p.y + q.y) / 2).rotated(by: angle)
			.translatedBy(x: cx, y: cy).scaledBy(x: a, y: b)
		path.addRelativeArc(center: .zero, radius: 1, startAngle: from, delta: delta, transform: t)
	}
}
