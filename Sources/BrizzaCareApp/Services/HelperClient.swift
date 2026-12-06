import Foundation
import BrizzaCore

enum HelperError: LocalizedError {
    case notInstalled
    case connectionFailed

    var errorDescription: String? {
        switch self {
        case .notInstalled:
            return "O serviço do Brizza Care ainda não foi ativado. Ative em Bateria ou nas boas-vindas."
        case .connectionFailed:
            return "Não foi possível falar com o serviço do Brizza Care. Tente reativá-lo."
        }
    }
}

/// Conversa com o serviço root pelo XPC. Cada chamada abre e fecha uma conexão.
enum HelperClient {
    static var isInstalled: Bool {
        FileManager.default.fileExists(atPath: AppIdentity.helperPlist.path)
    }

    static func protocolVersion() async -> Int? {
        try? await call { proxy, resume in
            proxy.protocolVersion { resume(.success($0)) }
        }
    }

    /// Remove itens de sistema. Retorna original → destino (vazio = apagado) e os que falharam.
    static func removeItems(_ paths: [String], quarantine: Bool) async throws -> (moved: [String: String], failed: [String]) {
        try await call { proxy, resume in
            proxy.removeItems(paths, quarantine: quarantine) { moved, failed in
                resume(.success((moved, failed)))
            }
        }
    }

    static func restoreItems(_ moves: [String: String]) async throws -> [String] {
        try await call { proxy, resume in
            proxy.restoreItems(moves) { resume(.success($0)) }
        }
    }

    static func runMaintenance(_ task: MaintenanceTask) async throws -> (succeeded: Bool, output: String) {
        try await call { proxy, resume in
            proxy.runMaintenance(task.rawValue) { succeeded, output in
                resume(.success((succeeded, output)))
            }
        }
    }

    static func setLaunchItem(_ path: String, enabled: Bool) async throws -> String {
        try await call { proxy, resume in
            proxy.setLaunchItem(path, enabled: enabled) { newPath, error in
                if let newPath {
                    resume(.success(newPath))
                } else {
                    resume(.failure(NSError(
                        domain: AppIdentity.bundleIdentifier,
                        code: 1,
                        userInfo: [NSLocalizedDescriptionKey: error ?? "Não deu certo"]
                    )))
                }
            }
        }
    }

    private static func call<Value>(
        _ body: @escaping (BrizzaHelperProtocol, @escaping (Result<Value, Error>) -> Void) -> Void
    ) async throws -> Value {
        guard isInstalled else { throw HelperError.notInstalled }
        let connection = NSXPCConnection(machServiceName: AppIdentity.helperMachService, options: .privileged)
        connection.remoteObjectInterface = NSXPCInterface(with: BrizzaHelperProtocol.self)
        connection.resume()
        defer { connection.invalidate() }

        return try await withCheckedThrowingContinuation { continuation in
            let once = Once()
            let resume: (Result<Value, Error>) -> Void = { result in
                guard once.claim() else { return }
                continuation.resume(with: result)
            }
            let proxy = connection.remoteObjectProxyWithErrorHandler { _ in
                resume(.failure(HelperError.connectionFailed))
            }
            guard let helper = proxy as? BrizzaHelperProtocol else {
                resume(.failure(HelperError.connectionFailed))
                return
            }
            body(helper, resume)
        }
    }
}

/// Garante que a continuação seja retomada uma vez só (resposta ou erro, o que vier primeiro).
private final class Once: @unchecked Sendable {
    private let lock = NSLock()
    private var used = false

    func claim() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if used { return false }
        used = true
        return true
    }
}
