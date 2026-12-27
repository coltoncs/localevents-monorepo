// swift-tools-version: 6.0
import PackageDescription

// Foundation only, so the tests also run on Linux.
let package = Package(
    name: "EventsCore",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [.library(name: "EventsCore", targets: ["EventsCore"])],
    targets: [
        .target(name: "EventsCore"),
        .testTarget(name: "EventsCoreTests", dependencies: ["EventsCore"]),
    ]
)
