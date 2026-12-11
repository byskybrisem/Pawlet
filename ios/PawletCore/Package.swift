// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "PawletCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "PawletCore", targets: ["PawletCore"])],
    targets: [
        .target(name: "PawletCore", resources: [.copy("Resources/game-data.json")]),
        .testTarget(name: "PawletCoreTests", dependencies: ["PawletCore"]),
    ]
)
