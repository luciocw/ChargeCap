import Foundation

/// Todas as regras de limpeza do app, versionadas junto com o código e cobertas por testes.
public enum CleanupCatalog {
    /// Itens que nunca entram, mesmo dentro de pastas de cache: guardam login, chaves ou dados de sincronização.
    static let neverTouch: Set<String> = [
        "com.apple.bird", "com.apple.cloudkit", "cloudkit", "com.apple.icloud.fmfd",
        "com.apple.akd", "com.apple.nsurlsessiond", "com.apple.homed", "com.apple.containermanagerd",
        "familycircle", "com.apple.passd", ".ds_store", "keychains"
    ]

    public static let rules: [CleanupRule] = [
        CleanupRule(
            id: "user-caches",
            category: .appCaches,
            title: "Arquivos temporários de apps",
            explanation: "Cópias que os apps guardam para abrir mais rápido. Eles criam de novo quando precisam.",
            roots: [PathTemplate("~/Library/Caches")],
            removal: .delete,
            isSafeByDefault: true,
            excludedNames: neverTouch
        ),
        CleanupRule(
            id: "user-logs",
            category: .logs,
            title: "Registros dos apps",
            explanation: "Anotações que os apps fazem enquanto funcionam. Só servem para investigar problemas antigos.",
            roots: [PathTemplate("~/Library/Logs")],
            minimumAgeDays: 7,
            removal: .delete,
            isSafeByDefault: true
        ),
        CleanupRule(
            id: "crash-reports",
            category: .logs,
            title: "Relatórios de travamento",
            explanation: "Relatórios gerados quando um app fecha sozinho. Os antigos não ajudam em mais nada.",
            roots: [PathTemplate("/Library/Logs/DiagnosticReports")],
            minimumAgeDays: 7,
            removal: .delete,
            isSafeByDefault: true
        ),
        CleanupRule(
            id: "system-caches",
            category: .appCaches,
            title: "Arquivos temporários do sistema",
            explanation: "Caches compartilhados entre usuários. Normalmente seguros, mas alguns apps demoram mais na próxima abertura.",
            roots: [PathTemplate("/Library/Caches")],
            minimumAgeDays: 3,
            removal: .delete,
            isSafeByDefault: false,
            excludedNames: neverTouch.union(["com.apple.iconservices.store", "com.apple.amsengagementd.classicdatavault"])
        ),
        CleanupRule(
            id: "xcode-derived-data",
            category: .developer,
            title: "Sobras do Xcode",
            explanation: "Arquivos de compilação do Xcode. Ele gera tudo de novo na próxima vez que você compilar.",
            roots: [PathTemplate("~/Library/Developer/Xcode/DerivedData")],
            removal: .delete,
            isSafeByDefault: true
        ),
        CleanupRule(
            id: "simulator-caches",
            category: .developer,
            title: "Cache dos simuladores",
            explanation: "Temporários dos simuladores de iPhone e iPad.",
            roots: [PathTemplate("~/Library/Developer/CoreSimulator/Caches")],
            removal: .delete,
            isSafeByDefault: true
        ),
        CleanupRule(
            id: "xcode-device-support",
            category: .developer,
            title: "Suporte a aparelhos antigos do Xcode",
            explanation: "Arquivos de versões antigas do iOS usadas para testar em aparelhos. Só baixa de novo se você precisar.",
            roots: [PathTemplate("~/Library/Developer/Xcode/iOS DeviceSupport")],
            minimumAgeDays: 90,
            removal: .trash,
            isSafeByDefault: false
        ),
        CleanupRule(
            id: "package-caches",
            category: .developer,
            title: "Cache de pacotes (npm)",
            explanation: "Cópias de pacotes baixados pelo npm. Ele baixa de novo quando precisar.",
            roots: [PathTemplate("~/.npm/_cacache")],
            removal: .delete,
            isSafeByDefault: true
        ),
        CleanupRule(
            id: "mail-downloads",
            category: .downloads,
            title: "Anexos abertos no Mail",
            explanation: "Cópias de anexos que você abriu. Os originais continuam nos e-mails.",
            roots: [PathTemplate("~/Library/Containers/com.apple.mail/Data/Library/Mail Downloads")],
            removal: .trash,
            isSafeByDefault: true
        ),
        CleanupRule(
            id: "old-downloads",
            category: .downloads,
            title: "Downloads antigos",
            explanation: "Arquivos na pasta Downloads sem uso há mais de 90 dias. Revise antes: vão para a Lixeira.",
            roots: [PathTemplate("~/Downloads")],
            minimumAgeDays: 90,
            removal: .trash,
            isSafeByDefault: false
        ),
        CleanupRule(
            id: "trash",
            category: .trash,
            title: "Esvaziar a Lixeira",
            explanation: "O que já está na Lixeira. Depois de esvaziar, não dá para recuperar.",
            roots: [PathTemplate("~/.Trash")],
            removal: .delete,
            isSafeByDefault: false
        )
    ]

    public static func rule(id: String) -> CleanupRule? {
        rules.first { $0.id == id }
    }
}
