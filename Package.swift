// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "SimView", platforms: [.macOS(.v14)],
    products: [.executable(name: "SimView", targets: ["SimView"])],
    targets: [.executableTarget(name: "SimView"), .testTarget(name:"SimViewTests",dependencies:["SimView"])])
