// swift-tools-version: 5.9
import PackageDescription

let package = Package(
	name: "Trippy",
	platforms: [.macOS(.v12)],
	targets: [
		.executableTarget(
			name: "Trippy",
			path: "Sources/Trippy"
		),
	]
)
