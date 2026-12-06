import Foundation

/// Regras do que o serviço com privilégios aceita remover ou mover.
/// Tudo que chega do app passa por aqui: um bug na interface não consegue apagar o sistema.
public enum PrivilegedPathPolicy {
    public enum Verdict: Equatable, Sendable {
        case allowed
        case denied(String)
    }

    /// Pastas cujo conteúdo pode ser removido (nunca a pasta em si).
    static let removableRoots = [
        "/Library/Caches/",
        "/Library/Logs/",
        "/Library/Application Support/",
        "/Library/Preferences/",
        "/Library/LaunchAgents/",
        "/Library/LaunchDaemons/",
        "/Library/PrivilegedHelperTools/",
        "/Library/Internet Plug-Ins/",
        "/Library/Audio/Plug-Ins/",
        "/Applications/",
        "/Users/Shared/"
    ]

    /// Nunca, em hipótese nenhuma.
    static let forbiddenPrefixes = [
        "/System/", "/bin/", "/sbin/", "/usr/bin/", "/usr/sbin/", "/usr/lib/", "/usr/libexec/",
        "/private/var/db/", "/Library/Apple/", "/Library/Application Support/BrizzaCare/Desativados/"
    ]

    public static func validate(_ path: String) -> Verdict {
        guard path.hasPrefix("/") else { return .denied("caminho relativo") }
        let components = path.split(separator: "/", omittingEmptySubsequences: false)
        if components.contains("..") || components.contains(".") {
            return .denied("caminho com '..'")
        }
        let normalized = path.hasSuffix("/") ? String(path.dropLast()) : path
        if forbiddenPrefixes.contains(where: { normalized.hasPrefix($0) || normalized + "/" == $0 }) {
            return .denied("pasta protegida do sistema")
        }
        guard let root = removableRoots.first(where: { normalized.hasPrefix($0) }) else {
            return .denied("fora das pastas permitidas")
        }
        let remainder = normalized.dropFirst(root.count)
        guard !remainder.isEmpty else { return .denied("a própria pasta raiz") }

        let firstComponent = remainder.split(separator: "/").first.map(String.init) ?? ""
        if firstComponent.lowercased().hasPrefix("com.apple.") {
            return .denied("item da Apple")
        }
        if root == "/Applications/" {
            // Só apps inteiros (ou o que estiver dentro de uma pasta de app de terceiros).
            if firstComponent.lowercased() == "utilities" || firstComponent.lowercased() == "utilitários" {
                return .denied("apps do sistema")
            }
        }
        if root == "/Library/Application Support/", firstComponent == "BrizzaCare" {
            let rest = remainder.dropFirst(firstComponent.count)
            guard rest.hasPrefix("/Quarentena/") else { return .denied("arquivos do próprio Brizza Care") }
        }
        return .allowed
    }

    /// Item de inicialização do sistema que pode ser ligado e desligado.
    public static func validateLaunchItem(_ path: String) -> Verdict {
        let allowedFolders = ["/Library/LaunchAgents/", "/Library/LaunchDaemons/"]
        guard
            let folder = allowedFolders.first(where: { path.hasPrefix($0) }),
            path.hasSuffix(".plist")
        else { return .denied("não é um item de inicialização") }
        let name = String(path.dropFirst(folder.count))
        if name.contains("/") || name.contains("..") { return .denied("caminho inválido") }
        if name.lowercased().hasPrefix("com.apple.") { return .denied("item da Apple") }
        if name.hasPrefix(AppIdentity.helperLabel) { return .denied("o próprio serviço do Brizza Care") }
        return .allowed
    }
}
