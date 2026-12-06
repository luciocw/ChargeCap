import Foundation

/// Um arquivo afetado por uma ação, com o caminho para desfazer.
public struct HistoryItem: Codable, Hashable, Sendable {
    public let originalPath: String
    /// Onde foi parar (Lixeira ou quarentena). Nil = apagado de vez.
    public let movedToPath: String?
    public let size: Int64

    public init(originalPath: String, movedToPath: String?, size: Int64) {
        self.originalPath = originalPath
        self.movedToPath = movedToPath
        self.size = size
    }

    public var canRestore: Bool { movedToPath != nil }
}

public struct HistoryEntry: Codable, Identifiable, Hashable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case cleanup
        case uninstall
        case startup
        case maintenance
        case battery
    }

    public let id: UUID
    public let date: Date
    public let kind: Kind
    public let title: String
    public let items: [HistoryItem]
    public var restoredAt: Date?

    public init(id: UUID = UUID(), date: Date, kind: Kind, title: String, items: [HistoryItem], restoredAt: Date? = nil) {
        self.id = id
        self.date = date
        self.kind = kind
        self.title = title
        self.items = items
        self.restoredAt = restoredAt
    }

    public var bytesFreed: Int64 { items.reduce(0) { $0 + $1.size } }
    public var canUndo: Bool { restoredAt == nil && items.contains(where: \.canRestore) }
}

/// Histórico salvo em JSON na pasta do app. Guarda as últimas 200 ações.
public struct HistoryStore: Sendable {
    public static let limit = 200
    public let fileURL: URL

    public init(fileURL: URL = UserPaths().historyFile) {
        self.fileURL = fileURL
    }

    public func load() -> [HistoryEntry] {
        guard let data = try? Data(contentsOf: fileURL) else { return [] }
        return (try? Self.decoder.decode([HistoryEntry].self, from: data)) ?? []
    }

    @discardableResult
    public func append(_ entry: HistoryEntry) throws -> [HistoryEntry] {
        var entries = load()
        entries.insert(entry, at: 0)
        if entries.count > Self.limit { entries.removeLast(entries.count - Self.limit) }
        try save(entries)
        return entries
    }

    @discardableResult
    public func markRestored(_ id: UUID, at date: Date) throws -> [HistoryEntry] {
        var entries = load()
        guard let index = entries.firstIndex(where: { $0.id == id }) else { return entries }
        entries[index].restoredAt = date
        try save(entries)
        return entries
    }

    public func save(_ entries: [HistoryEntry]) throws {
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Self.encoder.encode(entries).write(to: fileURL, options: .atomic)
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}
