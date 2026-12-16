// swift-tools-version: 6.0
import PackageDescription

let package = Package(
	name: "sphragis",
	platforms: [.macOS(.v14)],
	targets: [
		.executableTarget(name: "sphragis", swiftSettings: [.swiftLanguageMode(.v5)]),
		.testTarget(name: "sphragisTests", dependencies: ["sphragis"], swiftSettings: [.swiftLanguageMode(.v5)]),
	]
)
