import AppKit

/// Everything a user can change. Read once, at start, from one JSON file.
struct Config {
	var mark: Mark
	var color = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
	var background = CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1)
	var desktop = CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1)
	var lockHeight: CGFloat = 120
	var lockCenter = CGPoint(x: 0.5, y: 0.565) // from the top left, as a share of the screen
	var menuHeight: CGFloat = 13
	var login: Motion? = Motion.presets["draw"]
	var unlock: Motion? = Config.uncovered(Motion.presets["fly"]!)

	func motion(_ intro: Intro) -> Motion? { intro == .login ? login : unlock }

	static let defaultURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".config/sphragis/config.json")

	/// The initials of the Mac account, so that it works before anything is configured.
	static var initials: String {
		let letters = NSFullUserName().split(separator: " ").compactMap(\.first).prefix(2)
		return letters.isEmpty ? "A" : String(letters).uppercased()
	}

	/// After an unlock only the mark itself passes over the desktop, with no background: people click at once.
	static func uncovered(_ motion: Motion) -> Motion {
		var m = motion
		m.reveal = nil
		return m
	}

	static func load(_ url: URL) throws -> Config {
		guard FileManager.default.fileExists(atPath: url.path) else {
			guard url == defaultURL else { throw MarkError("\(url.path) does not exist") }
			return Config(mark: try Mark(text: initials, font: nil, relativeTo: url))
		}
		return try parse(try readSmallFile(url), folder: url.deletingLastPathComponent())
	}

	static func parse(_ data: Data, folder: URL) throws -> Config {
		let json: Any
		do { json = try JSONSerialization.jsonObject(with: data) } catch {
			throw MarkError("the file is not valid JSON: \((error as NSError).userInfo[NSDebugDescriptionErrorKey] ?? error.localizedDescription)")
		}
		let root = try Section(json, "", ["mark", "colors", "lock", "menuBar", "login", "unlock"])
		let mark = try root.section("mark", ["text", "font", "svg"])
		let text = try mark?.string("text"), svg = try mark?.string("svg"), font = try mark?.string("font")
		if svg != nil, text != nil || font != nil { throw MarkError("mark: use either \"svg\" or \"text\" with \"font\", not both") }
		var config = Config(mark: try svg.map {
			try SVG.mark(at: URL(fileURLWithPath: ($0 as NSString).expandingTildeInPath, relativeTo: folder))
		} ?? Mark(text: text ?? initials, font: font, relativeTo: folder))

		if let colors = try root.section("colors", ["mark", "background", "desktop"]) {
			config.color = try colors.color("mark") ?? config.color
			config.background = try colors.color("background") ?? config.background
			config.desktop = try colors.color("desktop") ?? config.desktop
		}
		if let lock = try root.section("lock", ["height", "x", "y"]) {
			config.lockHeight = try lock.number("height", 10...600) ?? config.lockHeight
			config.lockCenter.x = try lock.number("x", 0...1) ?? config.lockCenter.x
			config.lockCenter.y = try lock.number("y", 0...1) ?? config.lockCenter.y
		}
		if let menu = try root.section("menuBar", ["height"]) {
			config.menuHeight = try menu.number("height", 6...20) ?? config.menuHeight
		}
		if let login = root.values["login"] { config.login = try motion(login, "login") }
		if let unlock = root.values["unlock"] {
			if (unlock as? [String: Any])?["reveal"] != nil {
				throw MarkError("unlock: \"reveal\" is only for login, because the unlock animation never covers the desktop")
			}
			config.unlock = try motion(unlock, "unlock").map(uncovered)
			if let m = config.unlock, m.seconds > 2 { throw MarkError("unlock: \"seconds\" can be 2 at most, because the mark passes over your windows") }
		}
		return config
	}

	private static func motion(_ value: Any, _ name: String) throws -> Motion? {
		if let preset = value as? String {
			if preset == "none" { return nil }
			guard let motion = Motion.presets[preset] else {
				throw MarkError("\(name): \"\(preset)\" is not one of \((Motion.presets.keys.sorted() + ["none"]).joined(separator: ", "))")
			}
			return motion
		}
		let s = try Section(value, name, ["seconds", "draw", "fill", "fillFrom", "appear", "travel", "vanish", "reveal", "easing"])
		guard let seconds = try s.number("seconds", 0.1...5) else { throw MarkError("\(name): \"seconds\" is missing") }
		return Motion(seconds: seconds, draw: try s.window("draw", seconds), fill: try s.window("fill", seconds),
			fillFrom: try s.choice("fillFrom") ?? .bottom, appear: try s.window("appear", seconds),
			travel: try s.window("travel", seconds), vanish: try s.window("vanish", seconds),
			reveal: try s.window("reveal", seconds), easing: try s.choice("easing") ?? .smooth)
	}
}

/// One object of the file. It refuses keys it does not know, so that a typo is reported and not ignored.
private struct Section {
	let values: [String: Any]
	let name: String

	init(_ json: Any, _ name: String, _ keys: [String]) throws {
		guard let values = json as? [String: Any] else { throw MarkError("\(name.isEmpty ? "the file" : name) must be an object { }") }
		if let unknown = values.keys.sorted().first(where: { !keys.contains($0) }) {
			throw MarkError("\(name.isEmpty ? "" : name + ": ")\"\(unknown)\" is not one of \(keys.joined(separator: ", "))")
		}
		self.values = values
		self.name = name
	}

	func section(_ key: String, _ keys: [String]) throws -> Section? { try values[key].map { try Section($0, key, keys) } }

	func string(_ key: String) throws -> String? {
		guard let value = values[key] else { return nil }
		guard let s = value as? String, !s.isEmpty else { throw MarkError("\(name): \"\(key)\" must be text") }
		return s
	}

	func number(_ key: String, _ range: ClosedRange<Double>) throws -> Double? {
		guard let value = values[key] else { return nil }
		guard let n = value as? Double, range.contains(n) else {
			throw MarkError("\(name): \"\(key)\" must be a number from \(String(format: "%g", range.lowerBound)) to \(String(format: "%g", range.upperBound))")
		}
		return n
	}

	func window(_ key: String, _ seconds: Double) throws -> ClosedRange<Double>? {
		guard let value = values[key] else { return nil }
		guard let w = value as? [Double], w.count == 2, w[0] >= 0, w[0] <= w[1], w[1] <= seconds else {
			throw MarkError("\(name): \"\(key)\" must be [start, end], in order and between 0 and \"seconds\"")
		}
		return w[0]...w[1]
	}

	func choice<T: RawRepresentable & CaseIterable>(_ key: String) throws -> T? where T.RawValue == String {
		guard let s = try string(key) else { return nil }
		guard let value = T(rawValue: s) else {
			throw MarkError("\(name): \"\(key)\" must be one of \(T.allCases.map(\.rawValue).joined(separator: ", "))")
		}
		return value
	}

	func color(_ key: String) throws -> CGColor? {
		guard let s = try string(key) else { return nil }
		guard let m = s.wholeMatch(of: #/#([0-9a-fA-F]{6})/#), let n = Int(m.output.1, radix: 16)
		else { throw MarkError("\(name): \"\(key)\" must look like \"#e9e4d4\"") }
		return CGColor(srgbRed: CGFloat(n >> 16) / 255, green: CGFloat(n >> 8 & 255) / 255, blue: CGFloat(n & 255) / 255, alpha: 1)
	}
}
