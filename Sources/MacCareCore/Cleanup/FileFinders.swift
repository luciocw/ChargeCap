import Foundation

/// Arquivos grandes e repetidos na pasta pessoal. Nada aqui é selecionado sozinho:
/// o usuário decide o que vai para a Lixeira.
public enum FileFinders {
    /// Pastas que nunca entram nas buscas (dados de apps, fotos, música, iCloud).
    public static let skippedFolderNames: Set<String> = [
        "Library", ".Trash", "Pictures", "Music", "Movies", "Photos Library.photoslibrary", ".git", "node_modules"
    ]

    public static let largeFileThreshold: Int64 = 200_000_000
    public static let duplicateMinimumSize: Int64 = 1_000_000

    /// Agrupa candidatos a duplicado: só tamanhos que se repetem, e depois pela impressão digital.
    /// - Parameter fingerprint: devolve um resumo do conteúdo (ex.: SHA-256) ou nil se não deu para ler.
    public static func duplicateGroups(
        _ files: [FileEntry],
        fingerprint: (URL) -> String?
    ) -> [[FileEntry]] {
        let bySize = Dictionary(grouping: files.filter { $0.size >= duplicateMinimumSize && !$0.isDirectory }, by: \.size)
        var groups: [[FileEntry]] = []
        for (_, sameSize) in bySize where sameSize.count > 1 {
            var byPrint: [String: [FileEntry]] = [:]
            for file in sameSize {
                guard let key = fingerprint(file.url) else { continue }
                byPrint[key, default: []].append(file)
            }
            for (_, same) in byPrint where same.count > 1 {
                // O mais antigo fica como "original" no topo.
                groups.append(same.sorted { $0.modifiedAt < $1.modifiedAt })
            }
        }
        return groups.sorted { ($0.first?.size ?? 0) * Int64($0.count) > ($1.first?.size ?? 0) * Int64($1.count) }
    }

    /// Espaço liberado ao manter só um de cada grupo.
    public static func reclaimableSize(_ groups: [[FileEntry]]) -> Int64 {
        groups.reduce(0) { total, group in
            total + (group.first?.size ?? 0) * Int64(max(0, group.count - 1))
        }
    }

    /// Percorre a pasta pessoal pulando as pastas protegidas. Devolve só arquivos.
    public static func walk(home: URL, shouldStop: () -> Bool = { false }) -> [FileEntry] {
        let keys: [URLResourceKey] = [
            .isDirectoryKey, .isSymbolicLinkKey, .totalFileAllocatedSizeKey, .fileAllocatedSizeKey,
            .contentModificationDateKey, .isPackageKey
        ]
        guard let enumerator = FileManager.default.enumerator(
            at: home,
            includingPropertiesForKeys: keys,
            options: [.skipsPackageDescendants],
            errorHandler: { _, _ in true }
        ) else { return [] }

        var files: [FileEntry] = []
        for case let url as URL in enumerator {
            if shouldStop() { break }
            let name = url.lastPathComponent
            guard let values = try? url.resourceValues(forKeys: Set(keys)), values.isSymbolicLink != true else { continue }
            if values.isDirectory == true, values.isPackage != true {
                if skippedFolderNames.contains(name) || name.hasPrefix(".") { enumerator.skipDescendants() }
                continue
            }
            if name.hasPrefix(".") { continue }
            let size = values.isPackage == true
                ? LocalFileSystem.directorySize(url)
                : Int64(values.totalFileAllocatedSize ?? values.fileAllocatedSize ?? 0)
            files.append(FileEntry(
                url: url,
                isDirectory: values.isPackage == true,
                size: size,
                modifiedAt: values.contentModificationDate ?? .distantPast
            ))
        }
        return files
    }
}

/// Uma pasta e quanto ela ocupa (para o mapa do disco).
public struct FolderUsage: Identifiable, Hashable, Sendable {
    public var id: URL { url }
    public let url: URL
    public let size: Int64

    public init(url: URL, size: Int64) {
        self.url = url
        self.size = size
    }

    public var name: String { url.lastPathComponent }
}
