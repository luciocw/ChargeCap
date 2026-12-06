import Foundation

#if canImport(ObjectiveC)
/// O que o serviço com privilégios sabe fazer. Cada método é uma ação fixa e validada
/// pelo serviço (`PrivilegedPathPolicy`); nada de comandos livres.
@objc public protocol MacCareHelperProtocol {
    /// Versão do protocolo do serviço, para o app saber se precisa atualizar.
    func protocolVersion(reply: @escaping (Int) -> Void)

    /// Remove itens de sistema. `quarantine` = mover para a quarentena (dá para desfazer).
    /// Responde com os caminhos para onde cada item foi (vazio se apagado) e uma mensagem de erro.
    func removeItems(
        _ paths: [String],
        quarantine: Bool,
        reply: @escaping (_ movedTo: [String: String], _ failed: [String]) -> Void
    )

    /// Devolve itens da quarentena ao lugar original.
    func restoreItems(_ moves: [String: String], reply: @escaping (_ failed: [String]) -> Void)

    /// Roda uma rotina de manutenção pelo identificador (`MaintenanceTask.rawValue`).
    func runMaintenance(_ taskID: String, reply: @escaping (_ succeeded: Bool, _ output: String) -> Void)

    /// Liga ou desliga um item de inicialização de /Library.
    func setLaunchItem(_ path: String, enabled: Bool, reply: @escaping (_ newPath: String?, _ error: String?) -> Void)
}
#endif
