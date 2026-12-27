// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "drivo_media_watermark",
    platforms: [
        .iOS("15.0")
    ],
    products: [
        .library(name: "drivo-media-watermark", targets: ["drivo_media_watermark"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework")
    ],
    targets: [
        .target(
            name: "drivo_media_watermark",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework")
            ],
            resources: [
                .process("PrivacyInfo.xcprivacy")
            ]
        )
    ]
)
