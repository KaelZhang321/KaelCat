// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "PawCursor",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "PawCursor", targets: ["PawCursor"])
    ],
    targets: [
        .executableTarget(
            name: "PawCursor",
            path: "Sources/PawCursor",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("CoreText"),
                .linkedFramework("QuartzCore"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("AudioToolbox"),
                .linkedFramework("Carbon"),
                .linkedLibrary("z")
            ]
        )
    ]
)
