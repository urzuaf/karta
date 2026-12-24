// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "KartaApp",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "KartaApp",
            path: "Sources/KartaApp"
        )
    ]
)
