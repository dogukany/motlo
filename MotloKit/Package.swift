// swift-tools-version: 6.2
//
// motlo's app-independent layers. The app target holds only the entry point and
// screens; business rules and data live here and are tested on the Mac with `swift test`.

import PackageDescription

let package = Package(
    name: "MotloKit",
    defaultLocalization: "en",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "MotloDomain", targets: ["MotloDomain"]),
        .library(name: "MotloData", targets: ["MotloData"]),
    ],
    targets: [
        // Pure Swift: concepts, country rules, due dates. No UI, no persistence.
        .target(name: "MotloDomain", resources: [.process("Localizable.xcstrings")]),
        // SwiftData models and the store.
        .target(
            name: "MotloData",
            dependencies: ["MotloDomain"],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        .testTarget(name: "MotloDomainTests", dependencies: ["MotloDomain"]),
        .testTarget(
            name: "MotloDataTests",
            dependencies: ["MotloData"],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
    ]
)
