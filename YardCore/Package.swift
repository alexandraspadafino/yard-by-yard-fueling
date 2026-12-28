// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "YardCore",
    platforms: [.iOS(.v17), .macOS(.v13)],
    products: [.library(name: "YardCore", targets: ["YardCore"])],
    targets: [
        .target(name: "YardCore"),
        // Plain executable checks, so they run without Xcode: swift run yardcheck
        .executableTarget(name: "yardcheck", dependencies: ["YardCore"]),
    ]
)
