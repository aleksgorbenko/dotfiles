// swift-tools-version: 6.4
import PackageDescription

internal let commonSwiftSettings: [SwiftSetting] = [
    .swiftLanguageMode(.v6),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
    .treatAllWarnings(as: .error),
]

internal let package = Package(
    name: "__APP__CLI",
    platforms: [.macOS("__MACOS__")],
    products: [
        .library(name: "__APP__CLI", targets: ["__APP__CLI"]),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser", from: "1.8.2"),
    ],
    targets: [
        .target(
            name: "__APP__CLI",
            dependencies: [
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
            ],
            swiftSettings: commonSwiftSettings
        ),
        .testTarget(
            name: "__APP__CLITests",
            dependencies: [
                "__APP__CLI",
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
            ],
            swiftSettings: commonSwiftSettings
        ),
    ]
)
