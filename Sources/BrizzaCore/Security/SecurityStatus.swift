import Foundation

/// Um item do painel de segurança.
public struct SecurityCheck: Identifiable, Hashable, Sendable {
    public enum State: String, Codable, Sendable {
        case ok
        case attention
        case unknown
    }

    public enum Kind: String, CaseIterable, Codable, Sendable {
        case fileVault
        case firewall
        case gatekeeper
        case systemIntegrity
        case xprotect
        case timeMachine
    }

    public var id: Kind { kind }
    public let kind: Kind
    public let state: State
    public let title: String
    public let detail: String
    /// Painel dos Ajustes do Sistema que resolve o aviso.
    public let settingsURL: String?

    public init(kind: Kind, state: State, title: String, detail: String, settingsURL: String?) {
        self.kind = kind
        self.state = state
        self.title = title
        self.detail = detail
        self.settingsURL = settingsURL
    }
}

/// Interpreta a saída dos comandos do macOS. Separado para ser testado sem um Mac.
public enum SecurityParsers {
    public static let privacySettings = "x-apple.systempreferences:com.apple.preference.security"
    public static let networkSettings = "x-apple.systempreferences:com.apple.Network-Settings.extension"
    public static let timeMachineSettings = "x-apple.systempreferences:com.apple.Time-Machine-Settings.extension"

    /// `fdesetup status` → "FileVault is On." / "FileVault is Off."
    public static func fileVault(_ output: String?) -> SecurityCheck {
        let state = onOff(output, on: "filevault is on", off: "filevault is off")
        return SecurityCheck(
            kind: .fileVault,
            state: state,
            title: state == .ok ? "Disco protegido (FileVault)" : "FileVault desligado",
            detail: state == .ok
                ? "Seus arquivos ficam ilegíveis sem a sua senha, mesmo se o Mac for roubado."
                : "Ligue para proteger seus arquivos se o Mac for perdido ou roubado.",
            settingsURL: privacySettings
        )
    }

    /// `socketfilterfw --getglobalstate` → "Firewall is enabled. (State = 1)"
    public static func firewall(_ output: String?) -> SecurityCheck {
        let text = output?.lowercased() ?? ""
        let state: SecurityCheck.State
        if text.contains("enabled") { state = .ok } else if text.contains("disabled") { state = .attention } else { state = .unknown }
        return SecurityCheck(
            kind: .firewall,
            state: state,
            title: state == .ok ? "Firewall ligado" : "Firewall desligado",
            detail: state == .ok
                ? "Conexões não autorizadas vindas da rede são bloqueadas."
                : "Recomendado ligar, principalmente em redes Wi-Fi públicas.",
            settingsURL: networkSettings
        )
    }

    /// `spctl --status` → "assessments enabled"
    public static func gatekeeper(_ output: String?) -> SecurityCheck {
        let state = onOff(output, on: "assessments enabled", off: "assessments disabled")
        return SecurityCheck(
            kind: .gatekeeper,
            state: state,
            title: state == .ok ? "Gatekeeper ativo" : "Gatekeeper desativado",
            detail: state == .ok
                ? "O macOS confere os apps antes de abrir."
                : "Apps de qualquer origem abrem sem conferência. Reative para mais segurança.",
            settingsURL: privacySettings
        )
    }

    /// `csrutil status` → "System Integrity Protection status: enabled."
    public static func systemIntegrity(_ output: String?) -> SecurityCheck {
        let text = output?.lowercased() ?? ""
        let state: SecurityCheck.State
        if text.contains("status: enabled") { state = .ok } else if text.contains("status: disabled") { state = .attention } else { state = .unknown }
        return SecurityCheck(
            kind: .systemIntegrity,
            state: state,
            title: state == .ok ? "Sistema protegido (SIP)" : "Proteção do sistema desligada",
            detail: state == .ok
                ? "Os arquivos do macOS não podem ser alterados por outros apps."
                : "Só é desligada de propósito. Se não foi você, procure ajuda técnica.",
            settingsURL: nil
        )
    }

    /// Versão do XProtect lida do Info.plist do pacote.
    public static func xprotect(version: String?) -> SecurityCheck {
        SecurityCheck(
            kind: .xprotect,
            state: version == nil ? .unknown : .ok,
            title: "Antivírus do macOS (XProtect)",
            detail: version.map { "Ativo, versão \($0). A Apple atualiza sozinha." } ?? "Não foi possível ler a versão.",
            settingsURL: nil
        )
    }

    /// `tmutil latestbackup` → ".../2026-12-01-103000" ou vazio/erro.
    /// `tmutil destinationinfo` → "No destinations configured." quando não há disco de backup.
    /// Sem data e com destino configurado, o mais provável é falta de permissão: o estado fica
    /// "desconhecido", para não acusar falta de backup de quem tem backup.
    public static func timeMachine(
        latestBackupOutput output: String?,
        destinationOutput: String? = nil,
        now: Date,
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) -> SecurityCheck {
        guard let date = backupDate(from: output, calendar: calendar) else {
            if destinationOutput?.lowercased().contains("no destinations configured") == true {
                return SecurityCheck(
                    kind: .timeMachine,
                    state: .attention,
                    title: "Time Machine não configurado",
                    detail: "Configure o Time Machine com um disco externo para não perder seus arquivos.",
                    settingsURL: timeMachineSettings
                )
            }
            return SecurityCheck(
                kind: .timeMachine,
                state: .unknown,
                title: "Não foi possível conferir o backup",
                detail: "Libere o Acesso Total ao Disco para o Brizza Care conferir a data do último backup.",
                settingsURL: timeMachineSettings
            )
        }
        let days = Int(now.timeIntervalSince(date) / 86_400)
        let isRecent = days <= 7
        return SecurityCheck(
            kind: .timeMachine,
            state: isRecent ? .ok : .attention,
            title: isRecent ? "Backup em dia" : "Último backup \(Formatting.relative(from: date, to: now))",
            detail: isRecent
                ? "Último backup \(Formatting.relative(from: date, to: now))."
                : "Conecte o disco do Time Machine para fazer um backup novo.",
            settingsURL: timeMachineSettings
        )
    }

    static func backupDate(from output: String?, calendar: Calendar) -> Date? {
        guard let line = output?.split(whereSeparator: \.isNewline).last else { return nil }
        let name = line.split(separator: "/").last.map(String.init) ?? ""
        let stamp = name.replacingOccurrences(of: ".backup", with: "").replacingOccurrences(of: ".previous", with: "")
        let parts = stamp.split(separator: "-")
        guard parts.count == 4,
              let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]),
              parts[3].count == 6, let time = Int(parts[3])
        else { return nil }
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = time / 10_000
        components.minute = (time / 100) % 100
        components.second = time % 100
        return calendar.date(from: components)
    }

    private static func onOff(_ output: String?, on: String, off: String) -> SecurityCheck.State {
        let text = output?.lowercased() ?? ""
        if text.contains(on) { return .ok }
        if text.contains(off) { return .attention }
        return .unknown
    }
}
