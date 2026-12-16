# After a macOS update

The position of the Apple logo, the size of the menu highlight and the names of three system messages
are measured or observed, not documented. Check them after every major update.

1. **The logo is covered.** Look at the top left corner: only the mark is visible, with no edge of the
   logo around it. If not, measure the logo again and change `Geometry.swift` (`menu` and `patch`).
2. **The highlight is whole.** Open the Apple menu: the grey shape around the mark has no gap. Then open
   the next menu: its shape is not cut. If not, change `highlight` in `Geometry.swift`, or
   `isAppleMenu` in `MenuBar.swift`.
3. **The unlock animation plays.** Lock with Control-Command-Q and unlock. If it does not play, macOS
   may have renamed `com.apple.screenIsUnlocked` (`App.swift`).
4. **Full screen is clean.** Make a window full screen: the mark disappears, and comes back after.
5. **The lock picture survived.** An update can reset the wallpaper. Choose it again.

Write the macOS version in the README when all five are fine.
