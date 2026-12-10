// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DoraemonCore",
    platforms: [
        .iOS(.v18),
        .macOS(.v15)
    ],
    products: [
        .library(name: "DoraemonDomain", targets: ["DoraemonDomain"]),
        .library(name: "DoraemonPersistence", targets: ["DoraemonPersistence"]),
        .library(name: "DoraemonAI", targets: ["DoraemonAI"]),
        .library(name: "DoraemonSpeech", targets: ["DoraemonSpeech"])
    ],
    targets: [
        .target(
            name: "DoraemonDomain"
        ),
        .target(
            name: "DoraemonPersistence",
            dependencies: ["DoraemonDomain"]
        ),
        .target(
            name: "DoraemonAI",
            dependencies: ["DoraemonDomain"]
        ),
        .target(
            name: "DoraemonSpeech",
            dependencies: ["DoraemonDomain"]
        ),
        .testTarget(
            name: "DoraemonCoreTests",
            dependencies: [
                "DoraemonDomain",
                "DoraemonPersistence",
                "DoraemonAI",
                "DoraemonSpeech"
            ]
        )
    ]
)
