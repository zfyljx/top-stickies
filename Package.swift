// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "TopStickies",
    platforms: [
        .macOS(.v13)
    ],
    targets: [
        .executableTarget(
            name: "TopStickies",
            path: "Sources/TopStickies"
        )
    ]
)
