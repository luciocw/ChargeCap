import Foundation

/// Rotinas de manutenção com um clique. Cada uma é um comando fixo: nada de texto livre.
public enum MaintenanceTask: String, CaseIterable, Codable, Identifiable, Sendable {
    case flushDNS
    case reindexSpotlight
    case thinTimeMachineSnapshots
    case freeMemory
    case rebuildLaunchServices
    case resetQuickLook
    case verifyDisk

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .flushDNS: return "Renovar a conexão com sites"
        case .reindexSpotlight: return "Reorganizar a busca (Spotlight)"
        case .thinTimeMachineSnapshots: return "Liberar cópias locais do Time Machine"
        case .freeMemory: return "Liberar memória"
        case .rebuildLaunchServices: return "Consertar o menu \"Abrir com\""
        case .resetQuickLook: return "Renovar as miniaturas"
        case .verifyDisk: return "Verificar o disco"
        }
    }

    public var explanation: String {
        switch self {
        case .flushDNS:
            return "Limpa os endereços de sites guardados. Ajuda quando uma página não abre, mas funciona no celular."
        case .reindexSpotlight:
            return "Refaz o índice da busca. Use se o Spotlight não encontra arquivos. Pode deixar o Mac lento por algumas horas."
        case .thinTimeMachineSnapshots:
            return "Apaga cópias de segurança temporárias guardadas no disco. Os backups no disco externo continuam."
        case .freeMemory:
            return "Esvazia a memória que o macOS guarda de reserva. O efeito é temporário."
        case .rebuildLaunchServices:
            return "Remove apps repetidos ou antigos da lista \"Abrir com\" do Finder."
        case .resetQuickLook:
            return "Gera de novo as miniaturas de arquivos. Ajuda quando a pré-visualização mostra a imagem errada."
        case .verifyDisk:
            return "Confere se o disco tem algum erro. Só verifica, não altera nada."
        }
    }

    public var symbolName: String {
        switch self {
        case .flushDNS: return "network"
        case .reindexSpotlight: return "magnifyingglass"
        case .thinTimeMachineSnapshots: return "clock.arrow.circlepath"
        case .freeMemory: return "memorychip"
        case .rebuildLaunchServices: return "square.stack.3d.up"
        case .resetQuickLook: return "photo.on.rectangle"
        case .verifyDisk: return "internaldrive"
        }
    }

    /// Precisa do serviço com privilégios.
    public var needsPrivileges: Bool {
        switch self {
        case .flushDNS, .reindexSpotlight, .thinTimeMachineSnapshots, .freeMemory, .verifyDisk: return true
        case .rebuildLaunchServices, .resetQuickLook: return false
        }
    }

    /// Comandos executados em sequência. Caminhos absolutos, sem shell.
    public var commands: [[String]] {
        switch self {
        case .flushDNS:
            return [["/usr/bin/dscacheutil", "-flushcache"], ["/usr/bin/killall", "-HUP", "mDNSResponder"]]
        case .reindexSpotlight:
            return [["/usr/bin/mdutil", "-E", "/"]]
        case .thinTimeMachineSnapshots:
            return [["/usr/bin/tmutil", "thinlocalsnapshots", "/", "999999999999", "4"]]
        case .freeMemory:
            return [["/usr/sbin/purge"]]
        case .rebuildLaunchServices:
            return [[
                "/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister",
                "-r", "-domain", "local", "-domain", "system", "-domain", "user"
            ]]
        case .resetQuickLook:
            return [["/usr/bin/qlmanage", "-r"], ["/usr/bin/qlmanage", "-r", "cache"]]
        case .verifyDisk:
            return [["/usr/sbin/diskutil", "verifyVolume", "/"]]
        }
    }

    /// Frase de resultado para mostrar ao usuário.
    public func resultMessage(succeeded: Bool) -> String {
        guard succeeded else { return "Não deu certo desta vez. Tente de novo mais tarde." }
        switch self {
        case .flushDNS: return "Pronto. Os sites serão buscados de novo."
        case .reindexSpotlight: return "Pronto. A busca está sendo refeita em segundo plano."
        case .thinTimeMachineSnapshots: return "Pronto. As cópias locais foram liberadas."
        case .freeMemory: return "Pronto. A memória de reserva foi esvaziada."
        case .rebuildLaunchServices: return "Pronto. A lista \"Abrir com\" foi refeita."
        case .resetQuickLook: return "Pronto. As miniaturas serão geradas de novo."
        case .verifyDisk: return "Pronto. Nenhum problema encontrado no disco."
        }
    }
}
