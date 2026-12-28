
// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "TonerMenuBar",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "TonerMenuBar", targets: ["TonerMenuBar"])
    ],
    dependencies: [
        .package(url: "https://github.com/darrellroot/SwiftSnmpKit", from: "0.2.0")
    ],
    targets: [
        .executableTarget(
            name: "TonerMenuBar",
            dependencies: ["SwiftSnmpKit"],
            path: "Sources/TonerMenuBar"
        )
    ]
)
