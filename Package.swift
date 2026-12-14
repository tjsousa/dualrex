// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "DualRex",
    platforms: [.macOS(.v13)],
    products: [.library(name: "DualRexCore", targets: ["DualRexCore"]),
               .executable(name: "DualRex", targets: ["DualRex"])],
    dependencies: [.package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.10.1")],
    targets: [
        .target(name: "DualRexCore", dependencies: [.product(name: "Sparkle", package: "Sparkle")], resources: [.copy("Layouts"), .copy("dualsense-front.jpg"), .copy("dualshock-layout.svg"), .copy("xbox-one.jpg"), .copy("switch-pro.jpg"), .copy("8bitdo-pro2.jpg")]),
        .executableTarget(name: "DualRex", dependencies: ["DualRexCore"]),
        .testTarget(name: "DualRexCoreTests", dependencies: ["DualRexCore"])
    ]
)
