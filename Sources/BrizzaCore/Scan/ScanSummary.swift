import Foundation

/// Resumo do Scan inteligente: o que mostrar nos três cartões e na frase do topo.
public struct ScanSummary: Equatable, Sendable {
    public let cleanableBytes: Int64
    public let securityWarnings: Int
    public let diskFreeFraction: Double?
    public let memoryUsedFraction: Double?
    public let batteryHealthPercent: Int?

    public init(
        cleanableBytes: Int64,
        securityWarnings: Int,
        diskFreeFraction: Double?,
        memoryUsedFraction: Double?,
        batteryHealthPercent: Int?
    ) {
        self.cleanableBytes = cleanableBytes
        self.securityWarnings = securityWarnings
        self.diskFreeFraction = diskFreeFraction
        self.memoryUsedFraction = memoryUsedFraction
        self.batteryHealthPercent = batteryHealthPercent
    }

    public enum Health: String, Equatable, Sendable {
        case good
        case fair
        case poor

        public var title: String {
            switch self {
            case .good: return "Boa"
            case .fair: return "Atenção"
            case .poor: return "Precisa de cuidado"
            }
        }
    }

    /// Saúde geral pelo pior indicador.
    public var health: Health {
        var result = Health.good
        if let free = diskFreeFraction {
            if free < 0.05 { return .poor }
            if free < 0.15 { result = .fair }
        }
        if let memory = memoryUsedFraction, memory > 0.92 { result = .fair }
        if let battery = batteryHealthPercent {
            if battery < 60 { return .poor }
            if battery < 80 { result = .fair }
        }
        return result
    }

    /// Nota de 0 a 100 para o anel do topo.
    public var score: Int {
        var score = 100
        let gigabytes = Double(cleanableBytes) / 1_000_000_000
        score -= min(20, Int(gigabytes * 2))
        score -= min(30, securityWarnings * 8)
        switch health {
        case .good: break
        case .fair: score -= 15
        case .poor: score -= 35
        }
        return max(0, min(100, score))
    }

    public var headline: String {
        if score >= 85 { return "Seu Mac está em boa forma" }
        if score >= 60 { return "Seu Mac precisa de uma ajeitada" }
        return "Seu Mac precisa de cuidado"
    }

    public var subtitle: String {
        var parts: [String] = []
        if cleanableBytes > 0 {
            parts.append("Dá para liberar \(Formatting.bytes(cleanableBytes)) com segurança")
        } else {
            parts.append("Nada para limpar agora")
        }
        switch securityWarnings {
        case 0: parts.append("nenhum aviso de segurança")
        case 1: parts.append("há 1 ponto para revisar")
        default: parts.append("há \(securityWarnings) pontos para revisar")
        }
        return parts.joined(separator: " e ") + "."
    }
}
