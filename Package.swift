// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DiskJanitor",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "DiskJanitor",
            path: "Sources/DiskJanitor",
            swiftSettings: [
                .swiftLanguageMode(.v5),
                .enableUpcomingFeature("BareSlashRegexLiterals"),
            ]
        ),
    ]
)
