// swift-tools-version: 6.2
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "PrototypeDiMLS",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        // Products define the executables and libraries a package produces, making them visible to other packages.
        .library(
            name: "PrototypeDiMLS",
            targets: ["PrototypeDiMLS"]
        )
    ],
    dependencies: [
        .package(
            url: "https://github.com/valpackett/SwiftCBOR.git",
            from: "0.6.0"
        ),
        .package(
            url: "https://github.com/apple/swift-crypto.git",
            from: "4.0.0"
        ),
        .package(
            url: "https://github.com/germ-network/DistributedMLS.git",
            branch: "mark/buildout"
        ),
        //for local dev
        //            .package(path: "../DistributedMLS"),
    ],
    targets: [
        // Targets are the basic building blocks of a package, defining a module or a test suite.
        // Targets can depend on other targets in this package and products from dependencies.
        .target(
            name: "PrototypeDiMLS",
            dependencies: [
                "DistributedMLS",
                "MLSrs",
                "SwiftCBOR",
                .product(name: "Crypto", package: "swift-crypto"),
            ]
        ),
        .binaryTarget(
            name: "MLSrs",
            url:
                "https://github.com/germ-network/mls-rs-uniffi/releases/download/1.1.6/MLSrs.xcframework.zip",
            checksum: "3af8bb4d322d5622c5fcf369ef467436bd38658b7cd2ee780a81bc056ee49867"
        ),
        .testTarget(
            name: "PrototypeDiMLSTests",
            dependencies: ["PrototypeDiMLS"]
        ),
    ]
)
