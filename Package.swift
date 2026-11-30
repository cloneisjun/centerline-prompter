// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Centerline",
    platforms: [.macOS("26.0")],
    products: [.executable(name: "Centerline", targets: ["Centerline"])],
    targets: [
        .target(name: "PrompterCore", resources: [.copy("Resources")]),
        .executableTarget(name: "Centerline", dependencies: ["PrompterCore"]),
        .executableTarget(name: "PrompterCoreChecks", dependencies: ["PrompterCore"], path: "Tests/PrompterCoreTests")
    ],
    swiftLanguageModes: [.v5]
)
