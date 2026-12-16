import AppKit

let usage = """
usage: sphragis [command] [--config FILE]

  run [--no-intro]             stay in the menu bar; plays the login animation first (default)
  init                         write a starter configuration with your initials
  check                        say whether the configuration is valid
  preview login|unlock         play one animation on the screen and quit
  wallpaper FILE.png           write the picture for the lock screen
  frames login|unlock FOLDER   write one animation as PNG frames, 60 per second

The configuration is ~/.config/sphragis/config.json unless --config names another file.
"""

func fail(_ message: String, code: Int32) -> Never {
	FileHandle.standardError.write(Data("sphragis: \(message)\n".utf8))
	exit(code)
}

func start(_ mode: App.Mode, _ config: Config) -> Never {
	let delegate = App(config, mode)
	NSApplication.shared.delegate = delegate
	NSApplication.shared.setActivationPolicy(.accessory)
	withExtendedLifetime(delegate) { NSApplication.shared.run() }
	exit(0)
}

var arguments = Array(CommandLine.arguments.dropFirst())
var url = Config.defaultURL
if let i = arguments.firstIndex(of: "--config") {
	guard i + 1 < arguments.count else { fail("--config needs a file", code: 64) }
	url = URL(fileURLWithPath: arguments[i + 1])
	arguments.removeSubrange(i...(i + 1))
}

do {
	switch (arguments.first ?? "run", Array(arguments.dropFirst())) {
	case ("run", []): start(.stay(intro: true), try Config.load(url))
	case ("run", ["--no-intro"]): start(.stay(intro: false), try Config.load(url))
	case ("init", []):
		let initials = String(decoding: try JSONEncoder().encode(Config.initials), as: UTF8.self)
		let starter = """
		{
		  "mark": { "text": \(initials) },
		  "colors": { "mark": "#ffffff", "background": "#000000", "desktop": "#000000" },
		  "lock": { "height": 120, "x": 0.5, "y": 0.565 },
		  "menuBar": { "height": 13 },
		  "login": "draw",
		  "unlock": "fly"
		}

		"""
		try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
		guard !FileManager.default.fileExists(atPath: url.path) else { fail("\(url.path) already exists", code: 73) }
		try Data(starter.utf8).write(to: url, options: .withoutOverwriting)
		print("wrote \(url.path)")
	case ("check", []):
		_ = try Config.load(url)
		print("\(FileManager.default.fileExists(atPath: url.path) ? url.path : "no configuration file, defaults in use"): ok")
	case ("preview", let a) where a.count == 1 && Intro(rawValue: a[0]) != nil:
		start(.preview(Intro(rawValue: a[0])!), try Config.load(url))
	case ("wallpaper", let a) where a.count == 1:
		try Export.wallpaper(try Config.load(url), to: URL(fileURLWithPath: a[0]))
	case ("frames", let a) where a.count == 2 && Intro(rawValue: a[0]) != nil:
		let config = try Config.load(url)
		guard let motion = config.motion(Intro(rawValue: a[0])!) else { fail("the \(a[0]) animation is \"none\"", code: 65) }
		print(try Export.frames(config, motion, to: URL(fileURLWithPath: a[1])), "frames")
	case ("help", _), ("--help", _), ("-h", _): print(usage)
	default: fail(usage, code: 64)
	}
} catch let error as MarkError {
	fail(error.description, code: 78)
} catch {
	fail(error.localizedDescription, code: 74)
}
