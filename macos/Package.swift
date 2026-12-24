// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Karta",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "Karta",
            path: "Sources/KartaApp"
        )
    ]
)
