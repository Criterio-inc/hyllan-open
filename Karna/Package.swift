// swift-tools-version:5.9
import PackageDescription

// Karna: Hyllans logik utan AppKit, så att den går att testa med `swift test`.
let package = Package(
    name: "Karna",
    platforms: [.macOS(.v14)],
    products: [.library(name: "Karna", targets: ["Karna"])],
    targets: [
        .target(name: "Karna"),
        .testTarget(name: "KarnaTests", dependencies: ["Karna"]),
    ]
)
