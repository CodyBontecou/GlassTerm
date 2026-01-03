// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "GlassTerm",
    platforms: [
        .iOS(.v18)
    ],
    products: [
        .library(
            name: "GlassTerm",
            targets: ["GlassTerm"]
        )
    ],
    dependencies: [
        // Terminal emulator
        .package(url: "https://github.com/migueldeicaza/SwiftTerm.git", from: "1.2.0"),

        // SSH client
        .package(url: "https://github.com/apple/swift-nio-ssh.git", from: "0.8.0"),

        // NIO for networking
        .package(url: "https://github.com/apple/swift-nio.git", from: "2.65.0")
    ],
    targets: [
        .target(
            name: "GlassTerm",
            dependencies: [
                "SwiftTerm",
                .product(name: "NIOSSH", package: "swift-nio-ssh"),
                .product(name: "NIOCore", package: "swift-nio"),
                .product(name: "NIOPosix", package: "swift-nio")
            ],
            path: "GlassTerm"
        )
    ]
)
