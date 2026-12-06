import Foundation

/// Como um item some depois de aprovado.
public enum RemovalMethod: String, Codable, Sendable {
    /// Apagado de vez. Só para coisas que os apps recriam sozinhos (caches, registros).
    case delete
    /// Vai para a Lixeira e pode voltar pelo Histórico.
    case trash
}

/// Onde a regra procura. `~` é a pasta pessoal do usuário.
public struct PathTemplate: Hashable, Sendable {
    public let raw: String

    public init(_ raw: String) {
        self.raw = raw
    }

    public func resolve(home: URL) -> URL {
        if raw == "~" { return home }
        if raw.hasPrefix("~/") {
            return home.appendingPathComponent(String(raw.dropFirst(2)), isDirectory: true)
        }
        return URL(fileURLWithPath: raw, isDirectory: true)
    }

    /// Fora da pasta do usuário, mexer exige o serviço com privilégios.
    public var isSystemPath: Bool { !raw.hasPrefix("~") }
}

public enum CleanupCategory: String, Codable, CaseIterable, Sendable {
    case appCaches
    case logs
    case developer
    case downloads
    case trash

    public var title: String {
        switch self {
        case .appCaches: return "Arquivos temporários"
        case .logs: return "Registros"
        case .developer: return "Ferramentas de programação"
        case .downloads: return "Downloads e anexos"
        case .trash: return "Lixeira"
        }
    }
}

/// Uma regra de limpeza. Nada fora das regras é tocado.
public struct CleanupRule: Identifiable, Hashable, Sendable {
    public let id: String
    public let category: CleanupCategory
    /// Nome para leigos ("Arquivos temporários de apps").
    public let title: String
    /// Uma frase explicando o que é e por que pode sair.
    public let explanation: String
    /// Pastas cujo CONTEÚDO (filhos diretos) entra na limpeza; a pasta em si fica.
    public let roots: [PathTemplate]
    /// Só itens sem alteração há pelo menos estes dias.
    public let minimumAgeDays: Int
    public let removal: RemovalMethod
    /// Entra no "Resolver" sem o usuário precisar marcar.
    public let isSafeByDefault: Bool
    /// Nomes de itens que nunca saem (comparação exata, sem diferenciar maiúsculas).
    public let excludedNames: Set<String>

    public init(
        id: String,
        category: CleanupCategory,
        title: String,
        explanation: String,
        roots: [PathTemplate],
        minimumAgeDays: Int = 0,
        removal: RemovalMethod,
        isSafeByDefault: Bool,
        excludedNames: Set<String> = []
    ) {
        self.id = id
        self.category = category
        self.title = title
        self.explanation = explanation
        self.roots = roots
        self.minimumAgeDays = minimumAgeDays
        self.removal = removal
        self.isSafeByDefault = isSafeByDefault
        self.excludedNames = Set(excludedNames.map { $0.lowercased() })
    }

    public var needsPrivileges: Bool { roots.contains { $0.isSystemPath } }

    public func excludes(name: String) -> Bool {
        excludedNames.contains(name.lowercased())
    }
}
