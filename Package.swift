// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "XSnowOnMac",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "XSnowOnMac",
            path: "Sources/XSnowOnMac"
        )
    ]
)
