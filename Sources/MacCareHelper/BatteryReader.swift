import ChargeCapCore
import Foundation
import IOKit
import IOKit.ps

enum BatteryReaderError: Error, CustomStringConvertible {
    case noInternalBattery

    var description: String {
        switch self {
        case .noInternalBattery:
            return "Nenhuma bateria interna encontrada"
        }
    }
}

/// Lê a bateria pelas APIs públicas do macOS (IOPowerSources + registro AppleSmartBattery).
enum BatteryReader {
    /// Vida útil oficial da bateria do MacBook Pro 2017, usada se o Mac não informar.
    static let fallbackDesignCycleCount = 1000

    static func read() throws -> BatterySnapshot {
        let powerSource = try internalBatteryDescription()
        let registry = smartBatteryProperties()

        let current = intValue(powerSource[kIOPSCurrentCapacityKey]) ?? 0
        let maximum = intValue(powerSource[kIOPSMaxCapacityKey]) ?? 100
        let percent = maximum > 0 ? Int((Double(current) / Double(maximum) * 100).rounded()) : current

        let state = powerSource[kIOPSPowerSourceStateKey] as? String
        let isPluggedIn = state == kIOPSACPowerValue

        // Nos Intel, "MaxCapacity" e "DesignCapacity" vêm em mAh. Versões novas do
        // macOS também expõem "AppleRawMaxCapacity", que é a medida mais fiel.
        let maxCapacity = intValue(registry["AppleRawMaxCapacity"]) ?? intValue(registry["MaxCapacity"])
        let temperature = intValue(registry["Temperature"]).map { Double($0) / 100 }

        return BatterySnapshot(
            percent: percent,
            isPluggedIn: isPluggedIn,
            isCharging: boolValue(powerSource[kIOPSIsChargingKey]) ?? false,
            isFullyCharged: boolValue(powerSource[kIOPSIsChargedKey]) ?? false,
            cycleCount: intValue(registry["CycleCount"]),
            designCycleCount: intValue(registry["DesignCycleCount9C"]) ?? fallbackDesignCycleCount,
            designCapacityMilliampHours: intValue(registry["DesignCapacity"]),
            maxCapacityMilliampHours: maxCapacity,
            temperatureCelsius: temperature,
            amperageMilliamps: signedValue(registry["InstantAmperage"]) ?? signedValue(registry["Amperage"])
        )
    }

    /// A corrente vem como inteiro de 64 bits que pode estar "sem sinal" no registro
    /// (ex.: 18446744073709550616 para -1000). Reinterpreta os bits como número com sinal.
    private static func signedValue(_ value: Any?) -> Int? {
        guard let number = value as? NSNumber else { return nil }
        return Int(truncatingIfNeeded: number.int64Value)
    }

    private static func internalBatteryDescription() throws -> [String: Any] {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
        else { throw BatteryReaderError.noInternalBattery }

        for source in list {
            guard
                let unmanaged = IOPSGetPowerSourceDescription(info, source),
                let description = unmanaged.takeUnretainedValue() as? [String: Any],
                description[kIOPSTypeKey] as? String == kIOPSInternalBatteryType
            else { continue }
            return description
        }
        throw BatteryReaderError.noInternalBattery
    }

    private static func smartBatteryProperties() -> [String: Any] {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != IO_OBJECT_NULL else { return [:] }
        defer { IOObjectRelease(service) }

        var properties: Unmanaged<CFMutableDictionary>?
        let result = IORegistryEntryCreateCFProperties(service, &properties, kCFAllocatorDefault, 0)
        guard result == KERN_SUCCESS,
              let dictionary = properties?.takeRetainedValue() as? [String: Any]
        else { return [:] }
        return dictionary
    }

    private static func intValue(_ value: Any?) -> Int? {
        if let number = value as? NSNumber { return number.intValue }
        return nil
    }

    private static func boolValue(_ value: Any?) -> Bool? {
        if let number = value as? NSNumber { return number.boolValue }
        return nil
    }
}
