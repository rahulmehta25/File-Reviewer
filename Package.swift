// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "ScreenshotReviewer",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "ScreenshotReviewer",
            path: "Sources",
            linkerSettings: [
                .linkedFramework("Vision"),
                .linkedFramework("Quartz")
            ]
        )
    ]
)
