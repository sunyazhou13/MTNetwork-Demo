// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "MTNetwork",
    platforms: [
        .iOS(.v13),
        .macOS(.v10_15),
        .tvOS(.v13),
        .watchOS(.v6)
    ],
    products: [
        .library(name: "MTNetwork", targets: ["MTNetwork"]),
        .executable(name: "MTNetworkDemo", targets: ["MTNetworkDemo"])
    ],
    dependencies: [
        .package(url: "https://github.com/Alamofire/Alamofire.git", .upToNextMinor(from: "5.12.2"))
    ],
    targets: [
        .target(name: "MTNetwork", dependencies: ["Alamofire"]),
        .executableTarget(name: "MTNetworkDemo", dependencies: ["MTNetwork"]),
        .testTarget(name: "MTNetworkTests", dependencies: ["MTNetwork"])
    ],
    swiftLanguageVersions: [.v5]
)
