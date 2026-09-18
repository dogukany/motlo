// swift-tools-version: 6.2
//
// motlo'nun uygulamadan bağımsız katmanları. Uygulama hedefi yalnızca giriş
// noktası ve ekranları taşır; iş kuralları ve veri burada, `swift test` ile
// Mac'te test edilir.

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
        // Saf Swift: kavramlar, ülke kuralları, vade hesabı. UI ve kalıcılık bilmez.
        .target(name: "MotloDomain", resources: [.process("Localizable.xcstrings")]),
        // SwiftData modelleri ve depo kurulumu.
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
