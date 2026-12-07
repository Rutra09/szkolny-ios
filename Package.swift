// swift-tools-version: 5.9
// szkolny-ios/Package.swift

import PackageDescription

let package = Package(
    name: "Szkolny",
    defaultLocalization: "pl",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "SzkolnyCore",
            targets: ["SzkolnyCore"]
        )
    ],
    dependencies: [
        .package(url: "https://github.com/groue/GRDB.swift.git", from: "6.29.3"),
        .package(url: "https://github.com/scinfu/SwiftSoup.git", from: "2.7.5")
    ],
    targets: [
        .target(
            name: "SzkolnyCore",
            dependencies: [
                .product(name: "GRDB", package: "GRDB.swift"),
                .product(name: "SwiftSoup", package: "SwiftSoup")
            ],
            path: "Sources/SzkolnyCore"
        ),
        .testTarget(
            name: "SzkolnyCoreTests",
            dependencies: ["SzkolnyCore"],
            path: "Tests/SzkolnyCoreTests"
        )
    ]
)
