import AppKit

/// Whether a screen shows its menu bar right now. The mark must never float where there is no Apple logo.
enum MenuBar {
	static func isVisible(on screen: NSScreen) -> Bool {
		let hidden: NSApplication.PresentationOptions = [.autoHideMenuBar, .hideMenuBar, .fullScreen]
		guard NSApp.currentSystemPresentationOptions.isDisjoint(with: hidden) else { return false }
		let top = (NSScreen.screens.first?.frame.maxY ?? 0) - screen.frame.maxY
		// After an unlock the bar slides down from above. For its last points the patch, as tall as the bar,
		// already covers the logo: waiting for the end would show it for a moment.
		return windows(level: .mainMenuWindow).contains {
			abs($0.minX - screen.frame.minX) < 1 && abs($0.minY - top) < 6 && $0.width > screen.frame.width / 2
		}
	}

	/// Whether the Apple menu is open on a screen. Menu windows carry a 75 pt shadow margin:
	/// the Apple menu starts at x 5, the next one at x 38 (measured on macOS 27.2).
	static func isAppleMenu(_ menu: CGRect, on screen: CGRect, barHeight: CGFloat, top: CGFloat) -> Bool {
		abs(menu.minX + 70 - screen.minX) < 12 && abs(menu.minY + 75 - (top - screen.maxY + barHeight)) < 12
	}

	/// Bounds, from the top left of the main screen, of the windows at one level. It needs no permission.
	static func windows(level: CGWindowLevelKey) -> [CGRect] {
		let all = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
		return all
			.filter { $0[kCGWindowLayer as String] as? Int == Int(CGWindowLevelForKey(level)) }
			.compactMap { ($0[kCGWindowBounds as String] as? NSDictionary).flatMap { CGRect(dictionaryRepresentation: $0) } }
	}
}
