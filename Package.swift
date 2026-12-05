// swift-tools-version:5.8
import PackageDescription

let package = Package(
    name: "ChargeCap",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "ChargeCap", targets: ["ChargeCapApp"]),
        .executable(name: "chargecapd", targets: ["ChargeCapDaemon"])
    ],
    targets: [
        // Regras de carga, modelos e formato dos arquivos. Não depende de nada do sistema.
        .target(
            name: "ChargeCapCore",
            path: "Sources/ChargeCapCore"
        ),
        // Acesso de baixo nível à SMC (controlador de energia) via IOKit.
        .target(
            name: "CSMC",
            path: "Sources/CSMC",
            linkerSettings: [
                .linkedFramework("IOKit", .when(platforms: [.macOS]))
            ]
        ),
        // Serviço que roda como root e aplica o limite.
        .executableTarget(
            name: "ChargeCapDaemon",
            dependencies: ["ChargeCapCore", "CSMC"],
            path: "Sources/ChargeCapDaemon",
            linkerSettings: [
                .linkedFramework("IOKit", .when(platforms: [.macOS]))
            ]
        ),
        // App de barra de menus (roda como usuário, sem privilégios).
        .executableTarget(
            name: "ChargeCapApp",
            dependencies: ["ChargeCapCore"],
            path: "Sources/ChargeCapApp"
        ),
        .testTarget(
            name: "ChargeCapCoreTests",
            dependencies: ["ChargeCapCore"],
            path: "Tests/ChargeCapCoreTests"
        )
    ]
)
