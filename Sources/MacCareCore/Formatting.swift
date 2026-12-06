import Foundation

/// Textos de tamanho e tempo em português, no padrão do Finder (1 GB = 1.000.000.000 bytes).
public enum Formatting {
    private static let units = ["bytes", "KB", "MB", "GB", "TB"]

    /// Ex.: 8_600_000_000 → "8,6 GB"; 512_000_000 → "512 MB"; 0 → "Zero KB".
    public static func bytes(_ value: Int64) -> String {
        guard value > 0 else { return "Zero KB" }
        if value < 1000 { return "\(value) bytes" }
        var amount = Double(value)
        var index = 0
        while amount >= 1000, index < units.count - 1 {
            amount /= 1000
            index += 1
        }
        let decimals = amount < 10 ? 1 : 0
        return "\(number(amount, decimals: decimals)) \(units[index])"
    }

    /// Número com vírgula decimal, sem separador de milhar para valores pequenos.
    public static func number(_ value: Double, decimals: Int) -> String {
        let factor = pow(10, Double(decimals))
        let rounded = (value * factor).rounded() / factor
        var text = String(format: "%.\(decimals)f", rounded).replacingOccurrences(of: ".", with: ",")
        if decimals > 0, text.hasSuffix(",0") {
            text.removeLast(2)
        }
        return text
    }

    /// Percentual inteiro: 0.183 → "18%".
    public static func percent(_ fraction: Double) -> String {
        "\(Int((min(max(fraction, 0), 1) * 100).rounded()))%"
    }

    /// Há quanto tempo, em linguagem simples: "agora", "há 5 minutos", "há 3 dias".
    public static func relative(from date: Date, to now: Date) -> String {
        let seconds = max(0, now.timeIntervalSince(date))
        switch seconds {
        case ..<60: return "agora"
        case ..<3600:
            let minutes = Int(seconds / 60)
            return minutes == 1 ? "há 1 minuto" : "há \(minutes) minutos"
        case ..<86_400:
            let hours = Int(seconds / 3600)
            return hours == 1 ? "há 1 hora" : "há \(hours) horas"
        default:
            let days = Int(seconds / 86_400)
            return days == 1 ? "há 1 dia" : "há \(days) dias"
        }
    }
}
