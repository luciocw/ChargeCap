// swift-tools-version:5.8
import PackageDescription

let package = Package(
    name: "MacCare",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "MacCare", targets: ["MacCareApp"]),
        .executable(name: "maccare-helper", targets: ["MacCareHelper"])
    ],
    targets: [
        // Regras de carga da bateria (o antigo ChargeCap), modelos e arquivos. Não depende do sistema.
        .target(
            name: "ChargeCapCore",
            path: "Sources/ChargeCapCore"
        ),
        // Regras do app: limpeza, desinstalador, inicialização, manutenção, segurança, monitor, histórico.
        // Também não depende do sistema, para ser testado por inteiro.
        .target(
            name: "MacCareCore",
            path: "Sources/MacCareCore"
        ),
        // Acesso de baixo nível à SMC (controlador de energia e sensores) via IOKit.
        .target(
            name: "CSMC",
            path: "Sources/CSMC",
            linkerSettings: [
                .linkedFramework("IOKit", .when(platforms: [.macOS]))
            ]
        ),
        // Serviço que roda como root: limite de carga e ações que pedem privilégio.
        .executableTarget(
            name: "MacCareHelper",
            dependencies: ["ChargeCapCore", "MacCareCore", "CSMC"],
            path: "Sources/MacCareHelper",
            linkerSettings: [
                .linkedFramework("IOKit", .when(platforms: [.macOS]))
            ]
        ),
        // O app (janela + barra de menus), roda como usuário, sem privilégios.
        .executableTarget(
            name: "MacCareApp",
            dependencies: ["ChargeCapCore", "MacCareCore", "CSMC"],
            path: "Sources/MacCareApp",
            linkerSettings: [
                .linkedFramework("IOKit", .when(platforms: [.macOS]))
            ]
        ),
        .testTarget(
            name: "ChargeCapCoreTests",
            dependencies: ["ChargeCapCore"],
            path: "Tests/ChargeCapCoreTests"
        ),
        .testTarget(
            name: "MacCareCoreTests",
            dependencies: ["MacCareCore"],
            path: "Tests/MacCareCoreTests"
        )
    ]
)
