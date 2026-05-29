// swift-tools-version:5.7
import PackageDescription

let package = Package(
    name: "radar",
    platforms: [.macOS(.v12)],
    targets: [
        .executableTarget(
            name: "radar",
            path: "Sources/radar",
            linkerSettings: [
                .linkedFramework("CoreWLAN"),
                .linkedFramework("Network")
            ]
        )
    ]
)
