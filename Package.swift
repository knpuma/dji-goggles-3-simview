// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "SimView", platforms: [.macOS(.v14)],
    products: [.executable(name: "SimView", targets: ["SimView"])],
    targets: [
        .target(
            name: "SimViewUSB",
            publicHeadersPath: "include",
            cSettings: [
                .unsafeFlags(["-I/opt/homebrew/Cellar/libusb/1.0.30/include"])
            ],
            linkerSettings: [
                .unsafeFlags([
                    "-Xlinker", "-force_load",
                    "-Xlinker", "/opt/homebrew/Cellar/libusb/1.0.30/lib/libusb-1.0.a",
                    "-framework", "IOKit",
                    "-framework", "CoreFoundation",
                    "-framework", "Security"
                ])
            ]
        ),
        .executableTarget(name: "SimView", dependencies: ["SimViewUSB"], resources: [.copy("Artwork/FlightCourse.jpg"), .copy("ReceiverPayload"), .copy("PlatformTools")]),
        .testTarget(name:"SimViewTests",dependencies:["SimView"])
    ])
