// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "InputContextRestore",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "InputContextRestore",
            path: "Sources",
            exclude: ["Info.plist"],
            linkerSettings: [
                .linkedFramework("Carbon"),
                .linkedFramework("ApplicationServices"),
            ]
        ),
        .testTarget(
            name: "InputContextRestoreTests",
            dependencies: ["InputContextRestore"],
            path: "Tests"
        ),
    ]
)
