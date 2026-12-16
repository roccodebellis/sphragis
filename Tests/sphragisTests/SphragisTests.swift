import AppKit
import XCTest
@testable import sphragis

final class SphragisTests: XCTestCase {
	private let here = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
	private var examples: URL { here.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("examples") }
	private let mac = CGSize(width: 1512, height: 982)

	private func config(_ json: String) throws -> Config { try Config.parse(Data(json.utf8), folder: here) }
	private func message(_ json: String) -> String {
		do { _ = try config(json); return "no error" } catch { return "\(error)" }
	}

	// MARK: Mark

	func testTextBecomesOneOutlinePerContour() throws {
		let mark = try Mark(text: "RD", font: "Helvetica-Bold", relativeTo: here)
		XCTAssertEqual(mark.contours.count, 4) // each letter and its hole
		let box = mark.path(in: CGRect(x: 10, y: 20, width: 100, height: 50)).boundingBoxOfPath
		XCTAssertEqual(box.minX, 10, accuracy: 0.01)
		XCTAssertEqual(box.maxY, 70, accuracy: 0.01)
	}

	func testSymbolsFromAnotherFontWork() throws {
		XCTAssertFalse(try Mark(text: "\u{2605}", font: "Helvetica-Bold", relativeTo: here).contours.isEmpty)
	}

	func testWhatCannotBeDrawnIsAnError() {
		XCTAssertTrue(message(#"{"mark":{"text":"\#u{1F525}"}}"#).contains("emoji"))
		XCTAssertTrue(message(#"{"mark":{"text":"  "}}"#).contains("no outline"))
		XCTAssertTrue(message(#"{"mark":{"text":"A","font":"NoSuchFont"}}"#).contains("not installed"))
		XCTAssertTrue(message(#"{"mark":{"text":"A","font":"missing.ttf"}}"#).contains("cannot read"))
		XCTAssertTrue(message(#"{"mark":{"svg":"missing.svg"}}"#).contains("cannot read"))
	}

	// MARK: SVG

	private func box(_ d: String) throws -> CGRect { try SVGPath.parse(d).boundingBoxOfPath }

	func testAbsoluteAndRelativePathsAgree() throws {
		let expected = CGRect(x: 10, y: 10, width: 20, height: 30)
		XCTAssertEqual(try box("M10 10L30 10L30 40L10 40Z"), expected)
		XCTAssertEqual(try box("m10,10h20v30h-20z"), expected)
		XCTAssertEqual(try box("M10 10 30 10 30 40 10 40z"), expected)
		XCTAssertEqual(try box("M10-.5.5.5"), CGRect(x: 0.5, y: -0.5, width: 9.5, height: 1))
	}

	func testArcsDrawACircle() throws {
		for d in ["M0 50A50 50 0 0 1 100 50A50 50 0 0 1 0 50Z", "M0 50a50 50 0 01100 0a50 50 0 01-100 0z"] {
			let b = try box(d)
			XCTAssertEqual(b.minX, 0, accuracy: 0.1); XCTAssertEqual(b.maxX, 100, accuracy: 0.1)
			XCTAssertEqual(b.minY, 0, accuracy: 0.1); XCTAssertEqual(b.maxY, 100, accuracy: 0.1)
		}
	}

	func testSmoothCurvesMirrorTheLastControlPoint() throws {
		XCTAssertEqual(try box("M0 0C0 10 10 10 10 0S20-10 20 0"), try box("M0 0C0 10 10 10 10 0C10-10 20-10 20 0"))
		XCTAssertEqual(try box("M0 0Q5 10 10 0T20 0"), try box("M0 0Q5 10 10 0Q15-10 20 0"))
	}

	func testBrokenPathsAreErrors() {
		for d in ["L1 1", "M0", "M0 0L1", "M0 0X1 1", "M0 0Z5", "M0 0A1 1 0 2 0 5 5"] {
			XCTAssertThrowsError(try SVGPath.parse(d), d)
		}
	}

	func testUnsupportedSVGIsRefused() throws {
		let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".svg")
		defer { try? FileManager.default.removeItem(at: file) }
		let box = "M0 0H9V9H0Z"
		for (body, word) in [
			("<circle r='5'/>", "circle"), ("<g transform='scale(2)'/>", "transform"), ("", "no filled <path>"),
			("<g fill='none' stroke='currentColor'><path d='\(box)'/></g>", "strokes"),
			("<path style='fill: none; stroke: red' d='\(box)'/>", "strokes"),
			("<defs><path d='\(box)'/></defs>", "no filled <path>"), ("<path d='M0 0H1e400V9Z'/>", "too large"),
			("<path d='M0 0H9e9V9Z'/>", "too large"),
		] {
			try Data("<svg xmlns='http://www.w3.org/2000/svg'>\(body)</svg>".utf8).write(to: file)
			XCTAssertThrowsError(try SVG.mark(at: file), body) { XCTAssertTrue("\($0)".contains(word), "\(body): \($0)") }
		}
	}

	func testFillRulesAndDirectionsDrawWhatABrowserDraws() throws {
		let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".svg")
		defer { try? FileManager.default.removeItem(at: file) }
		let whole = CGRect(x: 0, y: 0, width: 30, height: 30), middle = CGPoint(x: 15, y: 15)
		func covers(_ body: String) throws -> Bool {
			try Data("<svg xmlns='http://www.w3.org/2000/svg'>\(body)</svg>".utf8).write(to: file)
			return try SVG.mark(at: file).path(in: whole).contains(middle)
		}
		let outer = "M0 0H30V30H0Z", same = "M10 10H20V20H10Z", opposite = "M10 10V20H20V10Z"
		XCTAssertTrue(try covers("<path d='\(outer)\(same)'/>"))
		XCTAssertFalse(try covers("<path d='\(outer)\(opposite)'/>"))
		XCTAssertFalse(try covers("<g fill-rule='evenodd'><path d='\(outer)\(same)'/></g>"), "inherited rule")
		XCTAssertTrue(try covers("<path d='\(outer)'/><path d='\(opposite)'/>"), "two paths never cancel out")
		// Two half circles make a disc: with end points alone its direction cannot be told.
		let disc = "M10 15A5 5 0 0 0 20 15A5 5 0 0 0 10 15Z"
		XCTAssertTrue(try covers("<path d='\(outer)'/><path d='\(disc)'/>"), "curves count")
		XCTAssertTrue(try covers("<path d='\(outer)M1 1V3H3V1Z'/><path d='\(opposite)M11 11H12V12H11Z'/>"), "holes do not")
		// One path made of separate shapes drawn in both directions, with another path over one of them.
		let shapes = "M100 0H110V10H100Z M11 1V9H19V1Z M50 1V9H58V1Z"
		try Data("<svg xmlns='http://www.w3.org/2000/svg'><path d='\(shapes)'/><path d='M13 3H17V7H13Z'/></svg>".utf8).write(to: file)
		let drawn = try SVG.mark(at: file).path(in: CGRect(x: 0, y: 0, width: 99, height: 10)) // one to one, from x 11
		XCTAssertTrue(drawn.contains(CGPoint(x: 4, y: 5)), "separate shapes")
	}

	func testOddFilesAreRefused() {
		XCTAssertTrue(message(#"{"mark":{"svg":"/dev/zero"}}"#).contains("cannot read"))
		XCTAssertTrue(message(#"{"mark":{"text":"A","font":"~/../../dev/zero.ttf"}}"#).contains("cannot read"))
		XCTAssertTrue(message("{\"mark\":{\"text\":\"\(String(repeating: "A", count: 21))\"}}").contains("longer than 20"))
	}

	// MARK: Configuration

	func testEveryExampleIsValid() throws {
		for name in try FileManager.default.contentsOfDirectory(atPath: examples.path) where !name.hasPrefix(".") {
			XCTAssertNoThrow(try Config.load(examples.appendingPathComponent("\(name)/config.json")), name)
		}
	}

	func testAnEmptyFileMeansInitialsAndDefaults() throws {
		let c = try config("{}")
		XCTAssertEqual(c.login, Motion.presets["draw"])
		XCTAssertNil(c.unlock?.reveal)
	}

	func testMistakesAreNamed() {
		for (json, words) in [
			("{", "not valid JSON"), ("[]", "must be an object"), (#"{"colour":{}}"#, #""colour" is not one of"#),
			(#"{"colors":{"mark":"red"}}"#, "#e9e4d4"), (#"{"menuBar":{"height":90}}"#, "from 6 to 20"),
			(#"{"mark":{"svg":"a.svg","text":"A"}}"#, "not both"), (#"{"login":"spin"}"#, "draw, fade, fill, fly, none"),
			(#"{"login":{"draw":[0,1]}}"#, "seconds"), (#"{"login":{"seconds":60}}"#, "from 0.1 to 5"),
			(#"{"login":{"seconds":1,"fill":[0.5,2]}}"#, "between 0"), (#"{"login":{"seconds":1,"fill":[0.5,0.1]}}"#, "in order"),
			(#"{"login":{"seconds":1,"easing":"bouncy"}}"#, "smooth, linear"),
			(#"{"unlock":{"seconds":3}}"#, "2 at most"),
		] { XCTAssertTrue(message(json).contains(words), "\(json) -> \(message(json))") }
	}

	func testTheUnlockAnimationCanNeverCoverTheDesktop() throws {
		XCTAssertTrue(message(#"{"unlock":{"seconds":1,"reveal":[0,1]}}"#).contains("only for login"))
		for preset in Motion.presets.keys {
			XCTAssertNil(try config("{\"unlock\":\"\(preset)\"}").unlock?.reveal)
		}
		XCTAssertNil(try config(#"{"unlock":"none"}"#).unlock)
	}

	// MARK: Animation

	func testEveryPresetEndsWithTheDesktopUncovered() {
		for (name, motion) in Motion.presets {
			let end = Pose(motion, at: motion.seconds)
			XCTAssertEqual(end.background, 0, accuracy: 1e-9, name)
			XCTAssertTrue(end.travel == 1 || end.opacity == 0, name)
		}
	}

	func testAnOutlineWithoutFillingTimeFillsWhenItIsComplete() {
		let motion = Motion(seconds: 1, draw: 0...0.5)
		XCTAssertEqual(Pose(motion, at: 0.4).fill, 0)
		XCTAssertEqual(Pose(motion, at: 0.5).fill, 1)
	}

	func testTheOutlineTravelsWithTheMark() throws {
		var c = Config(mark: try Mark(text: "RD", font: nil, relativeTo: here))
		c.lockHeight = 100
		let g = Geometry(c, size: mac, barHeight: 33, picture: mac)
		// Only an outline, with nothing filled yet, that has already reached the menu bar.
		let layer = IntroLayer(c, Motion(seconds: 1, draw: 0...0.5, fill: 0.9...1, travel: 0...0.5), g, scale: 1)
		layer.show(at: 0.5)
		let ctx = CGContext(data: nil, width: 1512, height: 982, bitsPerComponent: 8, bytesPerRow: 1512, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0)!
		layer.render(in: ctx)
		let pixels = UnsafeBufferPointer(start: ctx.data!.assumingMemoryBound(to: UInt8.self), count: 1512 * 982)
		let lit = pixels.indices.filter { pixels[$0] > 40 }
		XCTAssertFalse(lit.isEmpty)
		XCTAssertTrue(lit.allSatisfy { g.menu.insetBy(dx: -2, dy: -2).contains(CGPoint(x: $0 % 1512, y: 981 - $0 / 1512)) })
	}

	// MARK: Geometry

	func testTheMarkStaysInsideThePatchWhateverItsShape() throws {
		for text in ["I", "RD", "SPHRAGIS"] {
			let c = Config(mark: try Mark(text: text, font: nil, relativeTo: here))
			let g = Geometry(c, size: mac, barHeight: 33, picture: mac)
			XCTAssertTrue(g.patch.contains(g.menu), text)
			XCTAssertLessThanOrEqual(g.patch.minX, 21 - 1.5, "the logo starts at 21")
			XCTAssertGreaterThanOrEqual(g.patch.maxX, 33.5 + 1.5, "the logo ends at 33.5")
			XCTAssertLessThanOrEqual(g.patch.maxX, 38.5, "the next menu's highlight starts at 38.5")
			XCTAssertTrue(CGRect(origin: .zero, size: mac).contains(g.lock), text)
		}
	}

	func testTheMarkKeepsItsPlaceWhenThePictureFillsAnotherScreen() throws {
		let c = try config("{}")
		let one = Geometry(c, size: mac, barHeight: 33, picture: mac).lock
		let two = Geometry(c, size: CGSize(width: 3024, height: 1964), barHeight: 24, picture: mac).lock
		XCTAssertEqual(two.midX, one.midX * 2, accuracy: 0.01)
		XCTAssertEqual(two.midY, one.midY * 2, accuracy: 0.01)
		XCTAssertEqual(two.height, one.height * 2, accuracy: 0.01)
	}

	func testTellsTheAppleMenuFromTheOthers() {
		// Window bounds recorded on macOS 27.2: the Apple menu, an app's menu, a context menu lower down.
		let screen = CGRect(origin: .zero, size: mac)
		let isApple = { MenuBar.isAppleMenu($0, on: screen, barHeight: 33, top: 982) }
		XCTAssertTrue(isApple(CGRect(x: -70, y: -41, width: 448, height: 455)))
		XCTAssertFalse(isApple(CGRect(x: -37, y: -41, width: 481, height: 396)))
		XCTAssertFalse(isApple(CGRect(x: -70, y: 300, width: 300, height: 300)))
	}
}
