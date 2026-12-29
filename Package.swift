// swift-tools-version:5.9
import PackageDescription

#if os(Windows)
let windowsPackages: [Package.Dependency] = [
    .package(url: "https://github.com/apple/swift-crypto.git", revision: "df01f95c89b1e93435419ed15ffd51c9d98293db"),
]
let windowsCoreDependencies: [Target.Dependency] = [
    .product(name: "Crypto", package: "swift-crypto", condition: .when(platforms: [.windows])),
]
let windowsTiledDependencies: [Target.Dependency] = ["zlib"]
let tiledLinkerSettings: [LinkerSetting] = []
let windowsTargets: [Target] = [
    .systemLibrary(name: "zlib", path: "Sources/WindowsZlib"),
]
#else
let windowsPackages: [Package.Dependency] = []
let windowsCoreDependencies: [Target.Dependency] = []
let windowsTiledDependencies: [Target.Dependency] = []
let tiledLinkerSettings: [LinkerSetting] = [.linkedLibrary("z")]
let windowsTargets: [Target] = []
#endif

let package = Package(
    name: "Loom",
    platforms: [.macOS(.v10_13)],
    products: [
        .library(name: "LoomBenchSupport", targets: ["LoomBenchSupport"]),
        .library(name: "LoomCore", targets: ["LoomCore"]),
        .library(name: "LoomCompiler", targets: ["LoomCompiler"]),
        .library(name: "LoomTiledImport", targets: ["LoomTiledImport"]),
        .library(name: "LoomUI", targets: ["LoomUI"]),
        .library(name: "LoomNavigation", targets: ["LoomNavigation"]),
        .library(name: "LoomTools", targets: ["LoomTools"]),
        .library(name: "LoomGalleryDemos", targets: ["LoomGalleryDemos"]),
        .library(name: "LoomCommandLine", targets: ["LoomCommandLine"]),
        .library(name: "Loom2D", targets: ["Loom2D"]),
        .library(name: "LoomModelPayload", targets: ["LoomModelPayload"]),
        .library(name: "LoomWireBytes", targets: ["LoomWireBytes"]),
        .library(name: "LoomAssetWire", targets: ["LoomAssetWire"]),
        .library(name: "LoomPayloadTransport", targets: ["LoomPayloadTransport"]),
        .library(name: "LoomAssetClient", targets: ["LoomAssetClient"]),
        .library(name: "LoomAssetServer", targets: ["LoomAssetServer"]),
        .library(name: "LoomCMSVerifierServer", targets: ["LoomCMSVerifierServer"]),
        .library(name: "Loom3D", targets: ["Loom3D"]),
        .library(name: "LoomGLTF", targets: ["LoomGLTF"]),
        .library(name: "Loom3DPhysics", targets: ["Loom3DPhysics"]),
        .library(name: "LoomGame", targets: ["LoomGame"]),
        .library(name: "LoomAudioPayload", targets: ["LoomAudioPayload"]),
        .library(name: "LoomAudio", targets: ["LoomAudio"]),
        .executable(name: "loomc", targets: ["loomc"]),
    ],
    dependencies: windowsPackages,
    targets: [
        .target(name: "LoomBenchSupport"),
        .target(name: "LoomAtomic"),
        .target(name: "LoomSIMD"),
        .target(name: "LoomGeometry"),
        .target(name: "LoomLayoutMath"),
        .target(name: "LoomGame", dependencies: [.target(name: "LoomSIMD", condition: .when(platforms: [.windows]))]),
        .target(name: "LoomTiledImport", dependencies: ["LoomGame", "LoomWireBytes", .target(name: "LoomSIMD", condition: .when(platforms: [.windows]))] + windowsTiledDependencies, linkerSettings: tiledLinkerSettings),
        .target(name: "LoomCore", dependencies: ["LoomAtomic", "LoomGame", "LoomWireBytes", .target(name: "LoomSIMD", condition: .when(platforms: [.windows])), .target(name: "LoomGeometry", condition: .when(platforms: [.windows])), .target(name: "LoomLayoutMath", condition: .when(platforms: [.windows]))] + windowsCoreDependencies),
        .target(name: "LoomCompiler", dependencies: ["LoomCore", "LoomGame", "LoomTiledImport", .target(name: "LoomGeometry", condition: .when(platforms: [.windows]))], resources: [.copy("Docs")]),
        .target(name: "LoomUI", dependencies: ["LoomCore", "LoomAtomic"]),
        .target(name: "LoomNavigation"),
        .target(name: "Loom2DAtomics"),
        .target(name: "LoomDeformables"),
        .target(name: "Loom2D", dependencies: ["LoomCore", "LoomUI", "Loom2DAtomics", "LoomDeformables", "LoomGame"]),
        .target(name: "LoomWireBytes"),
        .target(name: "LoomAssetWire", dependencies: ["LoomWireBytes"]),
        .target(name: "LoomPayloadTransport", dependencies: ["LoomWireBytes"]),
        .target(name: "LoomAssetClient", dependencies: ["LoomAssetWire", "LoomCore"]),
        .target(name: "LoomServiceSandbox", linkerSettings: [.linkedFramework("Security")]),
        .target(name: "LoomAssetServer", dependencies: ["LoomAssetWire", "LoomWireBytes", "LoomServiceSandbox"], linkerSettings: [.linkedLibrary("z")]),
        .target(name: "LoomCMSVerifierServer", dependencies: ["LoomAssetWire", "LoomServiceSandbox"], linkerSettings: [.linkedFramework("Security")]),
        .target(name: "LoomModelPayload", dependencies: ["LoomWireBytes"]),
        .target(name: "Loom3D", dependencies: ["LoomCore", "LoomUI", "Loom3DPhysics", "LoomModelPayload", "LoomDeformables", "LoomGame"]),
        .target(name: "LoomGLTF", dependencies: ["LoomModelPayload", "LoomWireBytes"]),
        .target(name: "LoomAudioPayload", dependencies: ["LoomWireBytes"]),
        .target(name: "LoomAudio", dependencies: ["LoomCore", "LoomUI", "LoomAudioPayload"], linkerSettings: [.linkedFramework("AVFoundation")]),
        .target(name: "Loom3DPhysics", dependencies: ["Loom2DAtomics"]),
        .target(name: "LoomTools", dependencies: ["LoomCore", "LoomCompiler", "LoomUI", "LoomBenchSupport", "LoomAssetClient", "LoomAssetWire"]),
        .target(name: "LoomGalleryDemos", dependencies: ["LoomCore", "LoomCompiler", "LoomUI", "LoomTools"],
                resources: [.copy("Resources/message-finder.loom"), .copy("Resources/message-finder-mask.png")]),
        .target(name: "LoomFuzz", dependencies: ["LoomCore", "LoomCompiler", "LoomUI", "LoomModelPayload", "LoomAudioPayload", "Loom3D", "LoomGLTF"]),
        .target(name: "LoomCommandLine", dependencies: ["LoomCompiler", "LoomCore", "LoomUI", "LoomTools", "LoomFuzz"]),
        .executableTarget(name: "loomc", dependencies: ["LoomCommandLine"]),
        .executableTarget(name: "loombench", dependencies: ["LoomCompiler", "LoomCore", "LoomUI", "LoomBenchSupport"]),
        .executableTarget(name: "loom2dbench", dependencies: ["Loom2D", "LoomCompiler", "LoomCore", "LoomUI"]),
        .executableTarget(name: "loom3dphysbench", dependencies: ["Loom3DPhysics"]),
        .testTarget(name: "Loom2DTests", dependencies: ["LoomDeformables", "LoomGame", "Loom2D", "LoomCore", "LoomCompiler", "LoomUI", "LoomTools", "LoomGalleryDemos"]),
        .testTarget(name: "Loom3DTests", dependencies: ["LoomTools", "LoomGalleryDemos", "LoomGLTF", "LoomGame", "LoomDeformables", "Loom3D", "Loom3DPhysics", "Loom2D", "LoomCore", "LoomCompiler", "LoomUI", "LoomModelPayload"]),
        .testTarget(name: "LoomGLTFTests", dependencies: ["LoomGLTF", "LoomModelPayload", "Loom3D"]),
        .executableTarget(name: "loomaudiobench", dependencies: ["LoomAudio", "LoomAudioPayload", "LoomUI"]),
        .testTarget(name: "LoomAudioTests", dependencies: ["LoomAudio", "LoomAudioPayload", "LoomCore", "LoomCompiler", "LoomUI"]),
        .testTarget(name: "Loom3DPhysicsTests", dependencies: ["Loom3DPhysics"]),
        .testTarget(name: "LoomAssetTests", dependencies: ["LoomAssetServer", "LoomAssetClient", "LoomAssetWire", "LoomPayloadTransport", "LoomCMSVerifierServer"]),
        .testTarget(name: "LoomSIMDTests", dependencies: ["LoomSIMD"]),
        .testTarget(name: "LoomGeometryTests", dependencies: ["LoomGeometry"]),
        .testTarget(name: "LoomLayoutMathTests", dependencies: ["LoomLayoutMath"]),
        .testTarget(name: "LoomCorePortabilityTests", dependencies: ["LoomCore"]),
        .testTarget(name: "LoomGameTests", dependencies: ["LoomGame", "LoomBenchSupport", "LoomTiledImport", .target(name: "LoomSIMD", condition: .when(platforms: [.windows]))]),
        .testTarget(name: "LoomTests", dependencies: ["LoomCore", "LoomCompiler", "LoomTools"]),
        .testTarget(name: "LoomUITests", dependencies: ["LoomCore", "LoomCompiler", "LoomUI", "LoomTools", "LoomFuzz"]),
    ] + windowsTargets
)
