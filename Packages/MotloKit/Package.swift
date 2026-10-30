// swift-tools-version: 6.2
import PackageDescription

// The data and its rules: the SwiftData models, their forms' drafts, the store,
// dates, amounts and typed numbers. No views and no text to translate: names
// and words stay in the app's String Catalog. The default isolation is left
// nonisolated, as a library's should be (SE-0466), so a widget's timeline can
// use it too; the features match the app target's Approachable Concurrency.
let package = Package(
    name: "MotloKit",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "MotloKit", targets: ["MotloKit"]),
    ],
    targets: [
        .target(
            name: "MotloKit",
            swiftSettings: [
                .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
                .enableUpcomingFeature("InferIsolatedConformances"),
                .enableUpcomingFeature("MemberImportVisibility"),
            ]
        ),
    ]
)
