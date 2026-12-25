// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "callora",
    platforms: [
        .iOS("15.0")
    ],
    products: [
        .library(name: "callora", targets: ["callora"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework")
    ],
    targets: [
        .target(
            name: "callora",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework")
            ],
            resources: [
                .process("PrivacyInfo.xcprivacy")
            ]
        )
    ]
)
