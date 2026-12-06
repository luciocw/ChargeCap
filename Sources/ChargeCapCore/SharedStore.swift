import Foundation

/// Onde app e serviço trocam informações.
/// A pasta pertence ao root, com grupo `admin` e permissão 775: o app (usuário admin)
/// grava as configurações e o serviço (root) grava o status.
public enum SharedPaths {
    public static let directory = URL(fileURLWithPath: "/Library/Application Support/BrizzaCare", isDirectory: true)
    public static let daemonLabel = "com.luciocw.brizzacare.helper"
    public static let daemonPlist = URL(fileURLWithPath: "/Library/LaunchDaemons/\(daemonLabel).plist")
    public static let daemonExecutable = URL(fileURLWithPath: "/Library/PrivilegedHelperTools/brizza-helper")
}

public struct SharedStore: Sendable {
    public let directory: URL

    public init(directory: URL = SharedPaths.directory) {
        self.directory = directory
    }

    public var settingsURL: URL { directory.appendingPathComponent("settings.json") }
    public var statusURL: URL { directory.appendingPathComponent("status.json") }

    /// Retorna `nil` se o arquivo ainda não existe.
    public func loadSettings() throws -> ChargeSettings? {
        try load(ChargeSettings.self, from: settingsURL)
    }

    public func saveSettings(_ settings: ChargeSettings) throws {
        try save(settings.sanitized, to: settingsURL)
    }

    public func loadStatus() throws -> DaemonStatus? {
        try load(DaemonStatus.self, from: statusURL)
    }

    public func saveStatus(_ status: DaemonStatus) throws {
        try save(status, to: statusURL)
    }

    private func load<Value: Decodable>(_ type: Value.Type, from url: URL) throws -> Value? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let data = try Data(contentsOf: url)
        return try Self.decoder.decode(type, from: data)
    }

    private func save<Value: Encodable>(_ value: Value, to url: URL) throws {
        let data = try Self.encoder.encode(value)
        // Gravação atômica: escreve num arquivo temporário e renomeia.
        try data.write(to: url, options: .atomic)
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
