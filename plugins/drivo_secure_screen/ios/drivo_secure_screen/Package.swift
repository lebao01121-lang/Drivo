// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "drivo_secure_screen",
    platforms: [
        .iOS("15.0")
    ],
    products: [
        .library(name: "drivo-secure-screen", targets: ["drivo_secure_screen"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework")
    ],
    targets: [
        .target(
            name: "drivo_secure_screen",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework")
            ],
            resources: [
                .process("PrivacyInfo.xcprivacy")
            ]
        )
    ]
)
