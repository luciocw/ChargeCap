import AppKit
import Foundation
import BrizzaCore

/// Executa remoções: arquivos do usuário direto, arquivos do sistema pelo serviço.
/// Tudo vira uma entrada no Histórico.
enum CleanupExecutor {
    struct Outcome {
        var freed: Int64 = 0
        var failed: [URL] = []
        var historyItems: [HistoryItem] = []
    }

    struct Request {
        let url: URL
        let size: Int64
        let removal: RemovalMethod
    }

    static func remove(_ requests: [Request]) async -> Outcome {
        let home = FileManager.default.homeDirectoryForCurrentUser.path + "/"
        // Tenta como usuário o que é da pasta pessoal e o que vai para a Lixeira (ex.: apps
        // arrastados para Aplicativos). Itens do sistema a apagar de vez vão direto ao serviço,
        // para não ficarem pela metade por falta de permissão.
        // Sem o serviço instalado, tenta tudo como usuário (vale para apps arrastados para Aplicativos).
        let helperAvailable = HelperClient.isInstalled
        let goesToHelper: (Request) -> Bool = { request in
            helperAvailable && !request.url.path.hasPrefix(home) && request.removal == .delete
        }
        let direct = requests.filter { !goesToHelper($0) }
        let viaHelper = requests.filter(goesToHelper)

        var outcome = await Task.detached(priority: .userInitiated) {
            removeUserItems(direct)
        }.value
        let failedSet = Set(outcome.failed)
        let retry = direct.filter { helperAvailable && failedSet.contains($0.url) && !$0.url.path.hasPrefix(home) }
        outcome.failed.removeAll { url in retry.contains { $0.url == url } }
        let systemRequests = viaHelper + retry

        if !systemRequests.isEmpty {
            for removal in [RemovalMethod.delete, .trash] {
                let batch = systemRequests.filter { $0.removal == removal }
                guard !batch.isEmpty else { continue }
                do {
                    let result = try await HelperClient.removeItems(batch.map(\.url.path), quarantine: removal == .trash)
                    for request in batch {
                        if let destination = result.moved[request.url.path] {
                            outcome.freed += request.size
                            outcome.historyItems.append(HistoryItem(
                                originalPath: request.url.path,
                                movedToPath: destination.isEmpty ? nil : destination,
                                size: request.size
                            ))
                        } else {
                            outcome.failed.append(request.url)
                        }
                    }
                } catch {
                    outcome.failed.append(contentsOf: batch.map(\.url))
                }
            }
        }
        return outcome
    }

    private static func removeUserItems(_ requests: [Request]) -> Outcome {
        var outcome = Outcome()
        let manager = FileManager.default
        for request in requests {
            do {
                switch request.removal {
                case .delete:
                    try manager.removeItem(at: request.url)
                    outcome.historyItems.append(HistoryItem(originalPath: request.url.path, movedToPath: nil, size: request.size))
                case .trash:
                    var resulting: NSURL?
                    try manager.trashItem(at: request.url, resultingItemURL: &resulting)
                    outcome.historyItems.append(HistoryItem(
                        originalPath: request.url.path,
                        movedToPath: (resulting as URL?)?.path,
                        size: request.size
                    ))
                }
                outcome.freed += request.size
            } catch {
                outcome.failed.append(request.url)
            }
        }
        return outcome
    }

    /// Desfaz uma entrada do Histórico: traz de volta o que foi para a Lixeira ou para a quarentena.
    static func restore(_ entry: HistoryEntry) async -> Int {
        let quarantineRoot = AppIdentity.quarantineDirectory.path + "/"
        let restorable = entry.items.filter(\.canRestore)
        let fromQuarantine = restorable.filter { $0.movedToPath?.hasPrefix(quarantineRoot) == true }
        let fromTrash = restorable.filter { $0.movedToPath?.hasPrefix(quarantineRoot) != true }

        var restored = 0
        let manager = FileManager.default
        for item in fromTrash {
            guard let moved = item.movedToPath, manager.fileExists(atPath: moved), !manager.fileExists(atPath: item.originalPath) else { continue }
            do {
                try manager.createDirectory(
                    at: URL(fileURLWithPath: item.originalPath).deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                try manager.moveItem(atPath: moved, toPath: item.originalPath)
                restored += 1
            } catch {
                continue
            }
        }
        if !fromQuarantine.isEmpty {
            var moves: [String: String] = [:]
            for item in fromQuarantine {
                if let moved = item.movedToPath { moves[item.originalPath] = moved }
            }
            if let failed = try? await HelperClient.restoreItems(moves) {
                restored += moves.count - failed.count
            }
        }
        return restored
    }
}
