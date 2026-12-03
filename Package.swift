// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Dualbar",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(
            name: "Dualbar",
            targets: ["Dualbar"]
        )
    ],
    targets: [
        .executableTarget(
            name: "Dualbar",
            path: "Sources/Dualbar",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("Carbon"),
                .linkedFramework("ServiceManagement")
            ]
        )
    ]
)
