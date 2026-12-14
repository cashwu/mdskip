// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "mdskip",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "mdskip", targets: ["mdskip"])
    ],
    targets: [
        .target(name: "SearchPrivacyKit"),
        .executableTarget(name: "mdskip", dependencies: ["SearchPrivacyKit"]),
        .testTarget(name: "SearchPrivacyKitTests", dependencies: ["SearchPrivacyKit"]),
    ]
)
