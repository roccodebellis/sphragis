import AppKit

/// Accepts only a regular file of a sensible size: not a device, a pipe or something huge named by mistake.
func checkFile(_ url: URL, megabytes: Int) throws {
	let values = try? url.resolvingSymlinksInPath().resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
	guard values?.isRegularFile == true, let size = values?.fileSize else { throw MarkError("cannot read \(url.path)") }
	guard size <= megabytes * 1_000_000 else { throw MarkError("\(url.lastPathComponent) is larger than \(megabytes) MB") }
}

func readSmallFile(_ url: URL) throws -> Data {
	try checkFile(url, megabytes: 1)
	guard let data = try? Data(contentsOf: url) else { throw MarkError("cannot read \(url.path)") }
	return data
}

struct MarkError: Error, CustomStringConvertible {
	let description: String
	init(_ description: String) { self.description = description }
}

/// The user's mark as closed outlines, with its bounding box starting at the origin and y pointing up.
struct Mark {
	/// One path per contour, so that every outline can be traced at the same time.
	let contours: [CGPath]
	let size: CGSize

	init(_ path: CGPath) throws {
		let box = path.boundingBoxOfPath
		guard !box.isNull, box.width > 0, box.height > 0 else { throw MarkError("the mark is empty") }
		guard box.width.isFinite, box.height.isFinite else { throw MarkError("the mark has numbers that are too large") }
		var t = CGAffineTransform(translationX: -box.minX, y: -box.minY)
		contours = Mark.split(path.copy(using: &t)!)
		size = box.size
		// Each outline becomes a layer that is drawn at every frame.
		guard contours.count <= 200 else { throw MarkError("the mark has \(contours.count) separate outlines, and the limit is 200") }
	}

	/// Letters or symbols in an installed font, in a font file, or in the system font.
	init(text: String, font: String?, relativeTo folder: URL) throws {
		guard text.count <= 20 else { throw MarkError("the text of the mark is longer than 20 characters") }
		let font = try Mark.font(font, relativeTo: folder)
		let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font]))
		let path = CGMutablePath()
		for run in CTLineGetGlyphRuns(line) as! [CTRun] {
			// macOS switches font by itself when the chosen one lacks a character.
			let attributes = CTRunGetAttributes(run) as! [CFString: Any]
			let runFont = attributes[kCTFontAttributeName] as! CTFont
			let count = CTRunGetGlyphCount(run)
			var glyphs = [CGGlyph](repeating: 0, count: count)
			var positions = [CGPoint](repeating: .zero, count: count)
			CTRunGetGlyphs(run, CFRange(), &glyphs)
			CTRunGetPositions(run, CFRange(), &positions)
			if CTFontGetSymbolicTraits(runFont).contains(.traitColorGlyphs) {
				throw MarkError("\"\(text)\" has a colour emoji, which has no outline: use letters, a plain symbol or an SVG")
			}
			for (glyph, position) in zip(glyphs, positions) {
				guard let outline = CTFontCreatePathForGlyph(runFont, glyph, nil) else { continue } // a space
				path.addPath(outline, transform: CGAffineTransform(translationX: position.x, y: position.y))
			}
		}
		guard !path.isEmpty else { throw MarkError("\"\(text)\" has no outline to draw") }
		try self.init(path)
	}

	private static func font(_ name: String?, relativeTo folder: URL) throws -> NSFont {
		guard let name else { return .systemFont(ofSize: 1000, weight: .heavy) }
		if ["ttf", "otf", "ttc", "woff2"].contains((name as NSString).pathExtension.lowercased()) {
			let url = URL(fileURLWithPath: (name as NSString).expandingTildeInPath, relativeTo: folder)
			try checkFile(url, megabytes: 100) // fonts with Chinese or Japanese are large
			guard let found = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor], let first = found.first
			else { throw MarkError("cannot read the font file \(url.path)") }
			return CTFontCreateWithFontDescriptor(first, 1000, nil) as NSFont
		}
		guard let font = NSFont(name: name, size: 1000)
		else { throw MarkError("the font \"\(name)\" is not installed: use the PostScript name that Font Book shows") }
		return font
	}

	private static func split(_ path: CGPath) -> [CGPath] {
		var parts: [CGMutablePath] = []
		path.applyWithBlock { pointer in
			let e = pointer.pointee
			if e.type == .moveToPoint {
				parts.append(CGMutablePath())
				parts.last!.move(to: e.points[0])
				return
			}
			guard let part = parts.last else { return }
			switch e.type {
			case .addLineToPoint: part.addLine(to: e.points[0])
			case .addQuadCurveToPoint: part.addQuadCurve(to: e.points[1], control: e.points[0])
			case .addCurveToPoint: part.addCurve(to: e.points[2], control1: e.points[0], control2: e.points[1])
			case .closeSubpath: part.closeSubpath()
			default: break
			}
		}
		return parts.filter { !$0.boundingBoxOfPath.isEmpty }
	}

	// MARK: Placing it

	func contours(in rect: CGRect) -> [CGPath] {
		var t = CGAffineTransform(translationX: rect.minX, y: rect.minY)
			.scaledBy(x: rect.width / size.width, y: rect.height / size.height)
		return contours.map { $0.copy(using: &t)! }
	}

	func path(in rect: CGRect) -> CGPath {
		let p = CGMutablePath()
		contours(in: rect).forEach { p.addPath($0) }
		return p
	}

	/// The mark at a given height, or smaller when it would be wider than `maxWidth`.
	func rect(center: CGPoint, height: CGFloat, maxWidth: CGFloat = .infinity) -> CGRect {
		let k = min(height / size.height, maxWidth / size.width)
		let s = CGSize(width: size.width * k, height: size.height * k)
		return CGRect(x: center.x - s.width / 2, y: center.y - s.height / 2, width: s.width, height: s.height)
	}
}
