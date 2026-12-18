// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Proxmint",
    platforms: [.macOS(.v12), .iOS(.v15)],
    products: [.library(name: "Proxmint", targets: ["Proxmint"])],
    targets: [
        .target(name: "Proxmint"),
        .testTarget(name: "ProxmintTests", dependencies: ["Proxmint"]),
    ]
)
