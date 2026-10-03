// swift-tools-version: 6.2
//
// motlo's app-independent layers. The app target holds only the entry point and
// screens; business rules and data live here and are tested on the Mac with `swift test`.

import PackageDescription

let package = Package(
    name: "MotloKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "MotloDomain", targets: ["MotloDomain"]),
    ],
    targets: [
        // Pure Swift: categories, money, spending summaries and plan rules. No UI, no persistence.
        .target(name: "MotloDomain"),
        .testTarget(name: "MotloDomainTests", dependencies: ["MotloDomain"]),
    ]
)
