// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ShelfPaste",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "ShelfPaste", targets: ["ShelfPaste"])],
    targets: [
        .executableTarget(name: "ShelfPaste", linkerSettings: [.linkedFramework("Carbon")]),
        .testTarget(name: "ShelfPasteTests", dependencies: ["ShelfPaste"])
    ]
)
