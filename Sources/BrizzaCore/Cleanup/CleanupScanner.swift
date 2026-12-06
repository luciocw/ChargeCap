import Foundation

/// Um item encontrado por uma regra.
public struct CleanupItem: Identifiable, Hashable, Sendable {
    public var id: URL { url }
    public let url: URL
    public let size: Int64
    public let ruleID: String

    public init(url: URL, size: Int64, ruleID: String) {
        self.url = url
        self.size = size
        self.ruleID = ruleID
    }
}

/// Resultado de uma regra: os itens e o total.
public struct CleanupGroup: Identifiable, Hashable, Sendable {
    public var id: String { rule.id }
    public let rule: CleanupRule
    public let items: [CleanupItem]

    public init(rule: CleanupRule, items: [CleanupItem]) {
        self.rule = rule
        self.items = items
    }

    public var totalSize: Int64 { items.reduce(0) { $0 + $1.size } }
}

/// Aplica as regras ao disco. Não apaga nada: só lista.
public struct CleanupScanner: Sendable {
    public let fileSystem: FileSystemReading
    public let home: URL

    public init(fileSystem: FileSystemReading = LocalFileSystem(), home: URL = FileManager.default.homeDirectoryForCurrentUser) {
        self.fileSystem = fileSystem
        self.home = home
    }

    /// - Parameter protectedNames: nomes a pular (ex.: bundle IDs de apps abertos agora).
    public func scan(
        rules: [CleanupRule] = CleanupCatalog.rules,
        protectedNames: Set<String> = [],
        now: Date = Date()
    ) -> [CleanupGroup] {
        let protected = Set(protectedNames.map { $0.lowercased() }.filter { !$0.isEmpty })
        return rules.map { rule in
            let items = rule.roots.flatMap { root in
                scan(rule: rule, root: root.resolve(home: home), protected: protected, now: now)
            }
            return CleanupGroup(rule: rule, items: items.sorted { $0.size > $1.size })
        }
    }

    private func scan(rule: CleanupRule, root: URL, protected: Set<String>, now: Date) -> [CleanupItem] {
        let oldest = now.addingTimeInterval(-Double(rule.minimumAgeDays) * 86_400)
        return fileSystem.children(of: root).compactMap { entry in
            let lowered = entry.name.lowercased()
            guard
                !rule.excludes(name: entry.name),
                !Self.isProtected(lowered, by: protected),
                entry.size > 0,
                rule.minimumAgeDays == 0 || entry.modifiedAt <= oldest
            else { return nil }
            return CleanupItem(url: entry.url, size: entry.size, ruleID: rule.id)
        }
    }
}

extension CleanupScanner {
    /// Item pertence a um app aberto? Nome igual ou começando por "nome." (ex.: "com.google.Chrome.helper").
    static func isProtected(_ lowercasedName: String, by protected: Set<String>) -> Bool {
        if protected.contains(lowercasedName) { return true }
        return protected.contains { lowercasedName.hasPrefix($0 + ".") }
    }

    /// Nomes a proteger para os apps abertos agora: bundle ID, nome do app e a empresa
    /// (segunda parte do bundle ID), que muitos apps usam como pasta ("Google", "Microsoft").
    public static func protectedNames(runningBundleIDs: [String], runningAppNames: [String]) -> Set<String> {
        var names = Set<String>()
        for bundleID in runningBundleIDs {
            let lowered = bundleID.lowercased()
            names.insert(lowered)
            let parts = lowered.split(separator: ".")
            if parts.count >= 3, parts[1] != "apple", parts[1].count >= 3 {
                names.insert(String(parts[1]))
            }
        }
        for name in runningAppNames where name.count >= 3 {
            names.insert(name.lowercased())
        }
        return names
    }
}

/// O que o usuário escolheu limpar.
public struct CleanupSelection: Equatable, Sendable {
    public private(set) var selectedRuleIDs: Set<String>
    /// Itens desmarcados individualmente dentro de regras marcadas.
    public private(set) var excludedItems: Set<URL>

    public init(selectedRuleIDs: Set<String> = [], excludedItems: Set<URL> = []) {
        self.selectedRuleIDs = selectedRuleIDs
        self.excludedItems = excludedItems
    }

    /// Seleção inicial: só as regras seguras.
    public static func safeDefaults(for groups: [CleanupGroup]) -> CleanupSelection {
        CleanupSelection(selectedRuleIDs: Set(groups.filter { $0.rule.isSafeByDefault }.map(\.rule.id)))
    }

    public mutating func setRule(_ id: String, selected: Bool) {
        if selected { selectedRuleIDs.insert(id) } else { selectedRuleIDs.remove(id) }
    }

    public mutating func setItem(_ url: URL, selected: Bool) {
        if selected { excludedItems.remove(url) } else { excludedItems.insert(url) }
    }

    public func isSelected(_ item: CleanupItem) -> Bool {
        selectedRuleIDs.contains(item.ruleID) && !excludedItems.contains(item.url)
    }

    public func items(in groups: [CleanupGroup]) -> [CleanupItem] {
        groups.flatMap(\.items).filter(isSelected)
    }

    public func totalSize(in groups: [CleanupGroup]) -> Int64 {
        items(in: groups).reduce(0) { $0 + $1.size }
    }
}
