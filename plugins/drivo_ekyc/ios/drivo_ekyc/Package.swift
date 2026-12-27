// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "drivo_ekyc",
    platforms: [
        .iOS("15.0")
    ],
    products: [
        .library(name: "drivo-ekyc", targets: ["drivo_ekyc"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework")
    ],
    targets: [
        .target(
            name: "drivo_ekyc",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework")
            ],
            resources: [
                .process("PrivacyInfo.xcprivacy")
            ]
        )
    ]
)
