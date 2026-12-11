// swift-tools-version:6.2
import PackageDescription

let package = Package(
    name: "OrbitCore",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "OrbitCore", targets: ["OrbitCore"])
    ],
    targets: [
        .target(name: "OrbitCore")
    ]
)
