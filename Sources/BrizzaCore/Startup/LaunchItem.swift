import Foundation

/// Algo que abre sozinho com o Mac ou no login.
public struct LaunchItem: Identifiable, Hashable, Sendable {
    public enum Scope: String, Codable, Sendable {
        /// ~/Library/LaunchAgents: só deste usuário, sem senha.
        case user
        /// /Library/LaunchAgents: todos os usuários, ao fazer login.
        case systemAgent
        /// /Library/LaunchDaemons: roda com o Mac, antes do login.
        case systemDaemon

        public var title: String {
            switch self {
            case .user: return "Ao entrar na sua conta"
            case .systemAgent: return "Ao entrar em qualquer conta"
            case .systemDaemon: return "Ao ligar o Mac"
            }
        }

        public var needsPrivileges: Bool { self != .user }
    }

    public var id: URL { url }
    public let url: URL
    public let label: String
    public let program: String?
    public let scope: Scope
    public let isEnabled: Bool

    public init(url: URL, label: String, program: String?, scope: Scope, isEnabled: Bool) {
        self.url = url
        self.label = label
        self.program = program
        self.scope = scope
        self.isEnabled = isEnabled
    }

    /// Nome amigável: o nome do app no caminho do programa, ou a parte final do rótulo.
    public var displayName: String {
        if let program, let range = program.range(of: ".app/", options: .caseInsensitive) {
            let appPath = program[..<range.lowerBound]
            if let name = appPath.split(separator: "/").last { return String(name) }
        }
        let parts = label.split(separator: ".")
        if parts.count >= 3 {
            return parts.dropFirst(2).joined(separator: " ").capitalized
        }
        return label
    }

    public var isApple: Bool { label.lowercased().hasPrefix("com.apple.") }

    /// Lê um plist do launchd. Retorna nil se não for um item válido.
    public static func parse(data: Data, url: URL, scope: Scope, isEnabled: Bool) -> LaunchItem? {
        guard
            let object = try? PropertyListSerialization.propertyList(from: data, format: nil),
            let dictionary = object as? [String: Any],
            let label = dictionary["Label"] as? String, !label.isEmpty
        else { return nil }

        let program = (dictionary["Program"] as? String)
            ?? (dictionary["ProgramArguments"] as? [String])?.first
        let disabledInFile = dictionary["Disabled"] as? Bool ?? false
        return LaunchItem(url: url, label: label, program: program, scope: scope, isEnabled: isEnabled && !disabledInFile)
    }
}
