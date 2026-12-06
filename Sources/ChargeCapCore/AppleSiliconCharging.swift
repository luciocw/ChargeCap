import Foundation

/// Nos Macs Apple Silicon não existe teto de carga na SMC (o `BCLM` dos Intel).
/// O serviço liga e desliga a carga conforme o percentual, com uma folga para não ficar
/// alternando a cada 1%.
public enum ChargeInhibitPolicy {
    /// Quantos pontos abaixo do teto a carga volta a ser liberada.
    public static let hysteresis = 2

    /// - Returns: `true` se a carga deve ficar bloqueada.
    public static func shouldInhibit(percent: Int, ceiling: Int, currentlyInhibited: Bool) -> Bool {
        guard ceiling < 100 else { return false }
        if percent >= ceiling { return true }
        if currentlyInhibited, percent > ceiling - hysteresis { return true }
        return false
    }
}

/// Que tipo de controle de carga este Mac aceita.
public enum ChargeControlKind: String, Codable, Equatable, Sendable {
    /// MacBook Intel: teto de carga na SMC (`BCLM`).
    case intelChargeLimit
    /// MacBook Apple Silicon: liga/desliga a carga (`CHTE` ou `CH0B`/`CH0C`). Em teste (beta).
    case appleSiliconInhibit
    /// Sem bateria ou sem chaves conhecidas.
    case unsupported
}
