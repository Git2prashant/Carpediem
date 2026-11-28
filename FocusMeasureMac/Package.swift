// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FocusMeasure",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "FocusMeasure", targets: ["FocusMeasure"])],
    targets: [
        .executableTarget(
            name: "FocusMeasure",
            path: "Sources/FocusMeasure",
            resources: [.copy("Web")]
        )
    ]
)
