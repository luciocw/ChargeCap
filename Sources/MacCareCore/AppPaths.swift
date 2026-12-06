import Foundation

/// Identificadores e caminhos fixos do app e do serviço.
public enum AppIdentity {
    public static let bundleIdentifier = "com.luciocw.maccare"
    public static let appName = "MacCare"
    public static let helperLabel = "com.luciocw.maccare.helper"
    /// Nome do serviço XPC publicado pelo launchd para o app conversar com o serviço.
    public static let helperMachService = "com.luciocw.maccare.helper.xpc"
    public static let helperExecutable = URL(fileURLWithPath: "/Library/PrivilegedHelperTools/maccare-helper")
    public static let helperPlist = URL(fileURLWithPath: "/Library/LaunchDaemons/\(helperLabel).plist")
    /// Pasta compartilhada entre app e serviço (root:admin, 775).
    public static let sharedDirectory = URL(fileURLWithPath: "/Library/Application Support/MacCare", isDirectory: true)
    /// Itens de sistema removidos ficam aqui por um tempo, para dar para desfazer.
    public static let quarantineDirectory = sharedDirectory.appendingPathComponent("Quarentena", isDirectory: true)
    /// Itens de inicialização do sistema desativados pelo app.
    public static let disabledSystemLaunchItems = sharedDirectory.appendingPathComponent("Desativados", isDirectory: true)
    /// Versão do protocolo entre app e serviço. Mudou? O app pede para atualizar o serviço.
    public static let helperProtocolVersion = 1

    /// Instalação antiga (ChargeCap 1.0), migrada automaticamente.
    public enum Legacy {
        public static let label = "com.luciocw.chargecap.daemon"
        public static let directory = URL(fileURLWithPath: "/Library/Application Support/ChargeCap", isDirectory: true)
    }
}

/// Pastas do usuário usadas pelo app (sem privilégios).
public struct UserPaths: Sendable {
    public let home: URL

    public init(home: URL = FileManager.default.homeDirectoryForCurrentUser) {
        self.home = home
    }

    public var library: URL { home.appendingPathComponent("Library", isDirectory: true) }
    public var appSupport: URL {
        library.appendingPathComponent("Application Support/MacCare", isDirectory: true)
    }
    public var historyFile: URL { appSupport.appendingPathComponent("historico.json") }
    public var disabledLaunchAgents: URL {
        appSupport.appendingPathComponent("Itens desativados", isDirectory: true)
    }
}
