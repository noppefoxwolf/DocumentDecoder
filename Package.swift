// swift-tools-version: 6.4
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let sharedSwiftSettings: [SwiftSetting] = [
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
    .enableUpcomingFeature("MemberImportVisibility"),
    .enableUpcomingFeature("InferIsolatedConformances"),
    .enableUpcomingFeature("InternalImportsByDefault"),
]

let package = Package(
    name: "DocumentDecoder",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        // Products define the executables and libraries a package produces, making them visible to other packages.
        .library(
            name: "DocumentDecoder",
            targets: ["DocumentDecoder", "DocumentDecoderFoundation"]),
    ],
    targets: [
        // Targets are the basic building blocks of a package, defining a module or a test suite.
        // Targets can depend on other targets in this package and products from dependencies.
        .target(
            name: "DocumentDecoder",
            swiftSettings: sharedSwiftSettings
        ),
        .target(
            name: "DocumentDecoderFoundation",
            dependencies: [
                "DocumentDecoder",
            ],
            swiftSettings: sharedSwiftSettings
        ),
        .testTarget(
            name: "DocumentDecoderTests",
            dependencies: ["DocumentDecoder", "DocumentDecoderFoundation"]
        ),
    ]
)
