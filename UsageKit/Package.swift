// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "UsageKit",
    platforms: [.iOS(.v17), .macOS(.v13)],
    products: [.library(name: "UsageKit", targets: ["UsageKit"])],
    dependencies: [
        .package(url: "https://github.com/scinfu/SwiftSoup.git", exact: "2.14.9")
    ],
    targets: [
        .target(name: "UsageKit", dependencies: ["SwiftSoup"]),
        .testTarget(name: "UsageKitTests", dependencies: ["UsageKit"])
    ]
)
