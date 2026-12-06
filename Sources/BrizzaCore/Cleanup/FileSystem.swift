import Foundation

/// Informação mínima de um arquivo ou pasta para as regras decidirem.
public struct FileEntry: Hashable, Sendable {
    public let url: URL
    public let isDirectory: Bool
    /// Tamanho ocupado no disco (pastas: soma de tudo dentro).
    public let size: Int64
    public let modifiedAt: Date

    public init(url: URL, isDirectory: Bool, size: Int64, modifiedAt: Date) {
        self.url = url
        self.isDirectory = isDirectory
        self.size = size
        self.modifiedAt = modifiedAt
    }

    public var name: String { url.lastPathComponent }
}

/// O que o scanner precisa do disco. Nos testes, um disco de mentira em memória.
public protocol FileSystemReading: Sendable {
    /// Filhos diretos de uma pasta, já com o tamanho total de cada um. Pasta inexistente → vazio.
    func children(of directory: URL) -> [FileEntry]
}

/// Leitura real do disco, sem seguir atalhos (links simbólicos).
public struct LocalFileSystem: FileSystemReading {
    public init() {}

    private static let keys: [URLResourceKey] = [
        .isDirectoryKey, .isSymbolicLinkKey, .totalFileAllocatedSizeKey,
        .fileAllocatedSizeKey, .contentModificationDateKey
    ]

    public func children(of directory: URL) -> [FileEntry] {
        let manager = FileManager.default
        guard let items = try? manager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: Self.keys,
            options: []
        ) else { return [] }

        return items.compactMap { url in
            guard let values = try? url.resourceValues(forKeys: Set(Self.keys)) else { return nil }
            if values.isSymbolicLink == true { return nil }
            let isDirectory = values.isDirectory ?? false
            let size = isDirectory ? Self.directorySize(url) : Self.allocatedSize(values)
            return FileEntry(
                url: url,
                isDirectory: isDirectory,
                size: size,
                modifiedAt: values.contentModificationDate ?? .distantPast
            )
        }
    }

    static func allocatedSize(_ values: URLResourceValues) -> Int64 {
        Int64(values.totalFileAllocatedSize ?? values.fileAllocatedSize ?? 0)
    }

    /// Soma tudo dentro da pasta. Itens sem permissão de leitura são pulados.
    public static func directorySize(_ url: URL) -> Int64 {
        let keys: Set<URLResourceKey> = [.totalFileAllocatedSizeKey, .fileAllocatedSizeKey, .isSymbolicLinkKey]
        guard let enumerator = FileManager.default.enumerator(
            at: url,
            includingPropertiesForKeys: Array(keys),
            options: [],
            errorHandler: { _, _ in true }
        ) else { return 0 }

        var total: Int64 = 0
        for case let item as URL in enumerator {
            guard let values = try? item.resourceValues(forKeys: keys), values.isSymbolicLink != true else { continue }
            total += allocatedSize(values)
        }
        return total
    }
}
