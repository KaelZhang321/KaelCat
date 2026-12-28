// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "KaelCat",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "KaelCat", targets: ["KaelCat"])
    ],
    targets: [
        .executableTarget(
            name: "KaelCat",
            path: "Sources/KaelCat",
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
