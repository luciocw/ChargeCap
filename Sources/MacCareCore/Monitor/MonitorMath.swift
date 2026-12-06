import Foundation

/// Contadores de tempo da CPU (somados de todos os núcleos).
public struct CPUTicks: Equatable, Sendable {
    public var user: UInt64
    public var system: UInt64
    public var idle: UInt64
    public var nice: UInt64

    public init(user: UInt64, system: UInt64, idle: UInt64, nice: UInt64) {
        self.user = user
        self.system = system
        self.idle = idle
        self.nice = nice
    }

    /// Fração de uso entre duas leituras (0 a 1).
    public static func usage(from old: CPUTicks, to new: CPUTicks) -> Double {
        let busy = Double((new.user &- old.user) &+ (new.system &- old.system) &+ (new.nice &- old.nice))
        let idle = Double(new.idle &- old.idle)
        let total = busy + idle
        guard total > 0 else { return 0 }
        return min(max(busy / total, 0), 1)
    }
}

/// Memória em bytes, no mesmo critério do Monitor de Atividade ("Memória usada").
public struct MemoryStats: Equatable, Sendable {
    public var total: UInt64
    public var app: UInt64
    public var wired: UInt64
    public var compressed: UInt64

    public init(total: UInt64, app: UInt64, wired: UInt64, compressed: UInt64) {
        self.total = total
        self.app = app
        self.wired = wired
        self.compressed = compressed
    }

    public var used: UInt64 { min(total, app + wired + compressed) }
    public var usedFraction: Double { total > 0 ? Double(used) / Double(total) : 0 }

    /// A partir das páginas do `vm_statistics64`. "Memória de apps" = internas − purgáveis.
    public static func from(
        pageSize: UInt64,
        internalPages: UInt64,
        purgeablePages: UInt64,
        wiredPages: UInt64,
        compressedPages: UInt64,
        total: UInt64
    ) -> MemoryStats {
        let app = internalPages > purgeablePages ? internalPages - purgeablePages : 0
        return MemoryStats(
            total: total,
            app: app * pageSize,
            wired: wiredPages * pageSize,
            compressed: compressedPages * pageSize
        )
    }
}

/// Converte bytes da SMC em números. O tipo é deduzido pelo tamanho:
/// Intel usa 2 bytes (sp78 para temperatura, fpe2 para ventoinha); Apple Silicon usa float de 4 bytes.
public enum SensorDecoding {
    public static func temperature(_ bytes: [UInt8]) -> Double? {
        switch bytes.count {
        case 2:
            let value = Double(Int8(bitPattern: bytes[0])) + Double(bytes[1]) / 256
            return plausibleTemperature(value)
        case 4:
            return plausibleTemperature(Double(float(bytes)))
        default:
            return nil
        }
    }

    public static func fanSpeed(_ bytes: [UInt8]) -> Double? {
        switch bytes.count {
        case 2:
            let value = Double((UInt16(bytes[0]) << 6) + (UInt16(bytes[1]) >> 2))
            return value >= 0 && value < 10_000 ? value : nil
        case 4:
            let value = Double(float(bytes))
            return value >= 0 && value < 10_000 ? value : nil
        default:
            return nil
        }
    }

    /// Float de 32 bits em little-endian (formato "flt " da SMC dos Macs Apple).
    static func float(_ bytes: [UInt8]) -> Float {
        let bits = UInt32(bytes[0]) | UInt32(bytes[1]) << 8 | UInt32(bytes[2]) << 16 | UInt32(bytes[3]) << 24
        return Float(bitPattern: bits)
    }

    private static func plausibleTemperature(_ value: Double) -> Double? {
        value > 5 && value < 125 ? value : nil
    }

    /// Chaves de temperatura do processador, em ordem de preferência.
    public static let cpuTemperatureKeysIntel = ["TC0P", "TC0D", "TC0E", "TC0F", "TC1C"]
    public static let cpuTemperatureKeysAppleSilicon = ["Tp09", "Tp0T", "Tp01", "Tp05", "Tp0D", "Tp0b", "Tp0f", "Tp0j"]
    public static let fanKey = "F0Ac"
}

/// Histórico curto para os mini gráficos.
public struct RollingSeries: Equatable, Sendable {
    public let capacity: Int
    public private(set) var values: [Double] = []

    public init(capacity: Int) {
        self.capacity = capacity
    }

    public mutating func append(_ value: Double) {
        values.append(value)
        if values.count > capacity { values.removeFirst(values.count - capacity) }
    }
}
