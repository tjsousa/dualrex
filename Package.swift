// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "DualRex",
    platforms: [.macOS(.v13)],
    products: [.library(name: "DualRexCore", targets: ["DualRexCore"]),
               .executable(name: "DualRex", targets: ["DualRex"])],
    targets: [
        .target(name: "DualRexCore", resources: [.copy("Layouts"), .copy("rex-init.lua")]),
        .executableTarget(name: "DualRex", dependencies: ["DualRexCore"]),
        .testTarget(name: "DualRexCoreTests", dependencies: ["DualRexCore"])
    ]
)
