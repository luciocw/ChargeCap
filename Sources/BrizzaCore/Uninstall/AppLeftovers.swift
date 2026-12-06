import Foundation

/// Um app instalado.
public struct InstalledApp: Identifiable, Hashable, Sendable {
    public var id: URL { url }
    public let url: URL
    public let name: String
    public let bundleIdentifier: String?
    public let size: Int64
    public let isAppleApp: Bool

    public init(url: URL, name: String, bundleIdentifier: String?, size: Int64, isAppleApp: Bool) {
        self.url = url
        self.name = name
        self.bundleIdentifier = bundleIdentifier
        self.size = size
        self.isAppleApp = isAppleApp
    }
}

/// Encontra as sobras que um app deixa na Biblioteca.
public enum LeftoverMatcher {
    /// Pastas da Biblioteca do usuário onde os apps guardam coisas.
    public static let userLibraryFolders = [
        "Application Support", "Caches", "Preferences", "Containers", "Group Containers",
        "Saved Application State", "Logs", "HTTPStorages", "WebKit", "Cookies", "LaunchAgents",
        "Application Scripts"
    ]

    /// Mesmas pastas no nível do sistema (remoção pelo serviço).
    public static let systemLibraryFolders = [
        "/Library/Application Support", "/Library/Caches", "/Library/Preferences",
        "/Library/LaunchAgents", "/Library/LaunchDaemons", "/Library/PrivilegedHelperTools", "/Library/Logs"
    ]

    /// Nomes curtos ou genéricos demais geram falso positivo ("Mail", "Notes"): só valem pelo bundle ID.
    static let minimumNameLength = 5

    /// O item da Biblioteca pertence a este app?
    public static func matches(itemName: String, app: InstalledApp) -> Bool {
        let item = normalize(stripExtensions(itemName))
        guard !item.isEmpty else { return false }

        if let bundleID = app.bundleIdentifier?.lowercased(), bundleID.count >= 3 {
            // "com.empresa.app", "com.empresa.app.helper", "grupo.com.empresa.app", "com.empresa.app.savedState"
            if item == bundleID || item.hasPrefix(bundleID + ".") || item.hasSuffix("." + bundleID) {
                return true
            }
            if let teamPrefixed = item.split(separator: ".", maxSplits: 1).last, String(teamPrefixed) == bundleID {
                return true
            }
        }

        let name = normalize(app.name)
        guard name.count >= minimumNameLength else { return false }
        return item == name
    }

    /// Item com cara de bundle ID ("com.empresa.app") de um app que não está mais instalado.
    public static func isOrphan(itemName: String, installedBundleIDs: Set<String>) -> Bool {
        let item = stripExtensions(itemName).lowercased()
        let parts = item.split(separator: ".")
        guard parts.count >= 3, !item.hasPrefix("com.apple."), !item.hasPrefix("group.com.apple.") else { return false }
        guard ["com", "org", "net", "io", "app", "de", "br", "co", "dev", "me"].contains(String(parts[0])) else { return false }
        let installed = Set(installedBundleIDs.map { $0.lowercased() })
        return !installed.contains { item == $0 || item.hasPrefix($0 + ".") }
    }

    static func stripExtensions(_ name: String) -> String {
        var result = name
        for suffix in [".plist", ".savedstate", ".binarycookies", ".lockfile"] where result.lowercased().hasSuffix(suffix) {
            result = String(result.dropLast(suffix.count))
        }
        return result
    }

    static func normalize(_ value: String) -> String {
        value.lowercased().folding(options: [.diacriticInsensitive], locale: nil)
            .trimmingCharacters(in: .whitespaces)
    }
}
