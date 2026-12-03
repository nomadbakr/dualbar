// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ClaudeProfiles",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(
            name: "ClaudeProfiles",
            targets: ["ClaudeProfiles"]
        )
    ],
    targets: [
        .executableTarget(
            name: "ClaudeProfiles",
            path: "Sources/ClaudeProfiles",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("Carbon"),
                .linkedFramework("ServiceManagement")
            ]
        )
    ]
)
