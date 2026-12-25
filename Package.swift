// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "KnobKeys",
    platforms: [.macOS("14.4")],
    targets: [
        .target(name: "KnobKeysCore"),
        .executableTarget(name: "KnobKeys", dependencies: ["KnobKeysCore"]),
        .testTarget(name: "KnobKeysCoreTests", dependencies: ["KnobKeysCore"]),
    ]
)
