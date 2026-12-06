import CSMC
import Darwin
import Foundation
import BrizzaCore

/// Leituras ao vivo do Mac, atualizadas a cada 2 segundos enquanto alguém está olhando.
@MainActor
final class MonitorModel: ObservableObject {
    struct Snapshot: Equatable {
        var cpuUsage: Double = 0
        var memory = MemoryStats(total: 0, app: 0, wired: 0, compressed: 0)
        var diskTotal: Int64 = 0
        var diskAvailable: Int64 = 0
        var networkDownPerSecond: Double = 0
        var networkUpPerSecond: Double = 0
        var cpuTemperature: Double?
        var fanRPM: Double?

        var diskUsedFraction: Double {
            diskTotal > 0 ? Double(diskTotal - diskAvailable) / Double(diskTotal) : 0
        }

        var diskFreeFraction: Double {
            diskTotal > 0 ? Double(diskAvailable) / Double(diskTotal) : 0
        }
    }

    @Published private(set) var snapshot = Snapshot()
    @Published private(set) var cpuHistory = RollingSeries(capacity: 60)
    @Published private(set) var memoryHistory = RollingSeries(capacity: 60)

    private var previousTicks: CPUTicks?
    private var previousNetwork: (received: UInt64, sent: UInt64, date: Date)?
    private var timer: Task<Void, Never>?
    private var watchers = 0
    private let sensors = SensorReader()

    /// Começa a medir. Cada tela que mostra o monitor chama `start` e `stop`.
    func start() {
        watchers += 1
        guard timer == nil else { return }
        timer = Task { [weak self] in
            while !Task.isCancelled {
                await self?.sample()
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }

    func stop() {
        watchers = max(0, watchers - 1)
        guard watchers == 0 else { return }
        timer?.cancel()
        timer = nil
    }

    /// Uma leitura na hora (usada pelo Scan inteligente).
    func sampleOnce() async -> Snapshot {
        await sample()
        return snapshot
    }

    private func sample() async {
        let sensors = sensors
        let reading = await Task.detached(priority: .utility) { () -> (CPUTicks?, MemoryStats?, (Int64, Int64)?, (UInt64, UInt64)?, Double?, Double?) in
            (
                SystemReaders.cpuTicks(),
                SystemReaders.memory(),
                SystemReaders.disk(),
                SystemReaders.networkBytes(),
                sensors.cpuTemperature(),
                sensors.fanRPM()
            )
        }.value

        var next = snapshot
        let now = Date()
        if let ticks = reading.0 {
            if let previousTicks { next.cpuUsage = CPUTicks.usage(from: previousTicks, to: ticks) }
            previousTicks = ticks
        }
        if let memory = reading.1 { next.memory = memory }
        if let disk = reading.2 {
            next.diskTotal = disk.0
            next.diskAvailable = disk.1
        }
        if let network = reading.3 {
            if let previous = previousNetwork {
                let seconds = max(0.5, now.timeIntervalSince(previous.date))
                // Se uma interface some (VPN, cabo), o total diminui: aí a leitura vira zero.
                let received = network.0 >= previous.received ? network.0 - previous.received : 0
                let sent = network.1 >= previous.sent ? network.1 - previous.sent : 0
                next.networkDownPerSecond = Double(received) / seconds
                next.networkUpPerSecond = Double(sent) / seconds
            }
            previousNetwork = (network.0, network.1, now)
        }
        next.cpuTemperature = reading.4
        next.fanRPM = reading.5

        snapshot = next
        cpuHistory.append(next.cpuUsage)
        memoryHistory.append(next.memory.usedFraction)
    }
}

/// Leituras do sistema por APIs públicas (Mach, sysctl, getifaddrs).
enum SystemReaders {
    static func cpuTicks() -> CPUTicks? {
        var processorCount: natural_t = 0
        var info: processor_info_array_t?
        var infoCount: mach_msg_type_number_t = 0
        let result = host_processor_info(mach_host_self(), PROCESSOR_CPU_LOAD_INFO, &processorCount, &info, &infoCount)
        guard result == KERN_SUCCESS, let info else { return nil }
        defer {
            vm_deallocate(mach_task_self_, vm_address_t(bitPattern: info), vm_size_t(Int(infoCount) * MemoryLayout<integer_t>.stride))
        }
        var ticks = CPUTicks(user: 0, system: 0, idle: 0, nice: 0)
        for cpu in 0..<Int(processorCount) {
            let base = cpu * Int(CPU_STATE_MAX)
            ticks.user += UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_USER)]))
            ticks.system += UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_SYSTEM)]))
            ticks.idle += UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_IDLE)]))
            ticks.nice += UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_NICE)]))
        }
        return ticks
    }

    static func memory() -> MemoryStats? {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &stats) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        var pageSize: vm_size_t = 0
        host_page_size(mach_host_self(), &pageSize)
        return MemoryStats.from(
            pageSize: UInt64(pageSize),
            internalPages: UInt64(stats.internal_page_count),
            purgeablePages: UInt64(stats.purgeable_count),
            wiredPages: UInt64(stats.wire_count),
            compressedPages: UInt64(stats.compressor_page_count),
            total: ProcessInfo.processInfo.physicalMemory
        )
    }

    /// (total, disponível) do disco de inicialização, no mesmo critério do Finder.
    static func disk() -> (Int64, Int64)? {
        let url = URL(fileURLWithPath: "/")
        guard let values = try? url.resourceValues(forKeys: [
            .volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey
        ]) else { return nil }
        guard let total = values.volumeTotalCapacity else { return nil }
        return (Int64(total), values.volumeAvailableCapacityForImportantUsage ?? 0)
    }

    /// Bytes recebidos e enviados por todas as interfaces físicas.
    static func networkBytes() -> (UInt64, UInt64)? {
        var addresses: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&addresses) == 0, let first = addresses else { return nil }
        defer { freeifaddrs(addresses) }
        var received: UInt64 = 0
        var sent: UInt64 = 0
        var pointer: UnsafeMutablePointer<ifaddrs>? = first
        while let current = pointer {
            let entry = current.pointee
            if let address = entry.ifa_addr, address.pointee.sa_family == UInt8(AF_LINK), let data = entry.ifa_data {
                let name = String(cString: entry.ifa_name)
                if !name.hasPrefix("lo") {
                    let networkData = data.assumingMemoryBound(to: if_data.self).pointee
                    received += UInt64(networkData.ifi_ibytes)
                    sent += UInt64(networkData.ifi_obytes)
                }
            }
            pointer = entry.ifa_next
        }
        return (received, sent)
    }
}

/// Temperatura e ventoinha pela SMC (só leitura, não precisa de senha).
final class SensorReader: @unchecked Sendable {
    private let lock = NSLock()
    private var connection: UInt32?
    private var temperatureKey: String?
    private var triedOpen = false

    private func open() -> UInt32? {
        if let connection { return connection }
        guard !triedOpen else { return nil }
        triedOpen = true
        var handle: UInt32 = 0
        guard smc_open(&handle) == SMC_RESULT_OK else { return nil }
        connection = handle
        return handle
    }

    private func read(_ key: String, connection: UInt32) -> [UInt8]? {
        var bytes = [UInt8](repeating: 0, count: 32)
        var size: UInt32 = 0
        let capacity = UInt32(bytes.count)
        let result = bytes.withUnsafeMutableBufferPointer {
            smc_read_key(connection, key, $0.baseAddress, capacity, &size)
        }
        guard result == SMC_RESULT_OK, size > 0 else { return nil }
        return Array(bytes.prefix(Int(size)))
    }

    func cpuTemperature() -> Double? {
        lock.lock()
        defer { lock.unlock() }
        guard let connection = open() else { return nil }
        if let key = temperatureKey, let bytes = read(key, connection: connection) {
            return SensorDecoding.temperature(bytes)
        }
        let keys = SystemInfo.isAppleSilicon
            ? SensorDecoding.cpuTemperatureKeysAppleSilicon
            : SensorDecoding.cpuTemperatureKeysIntel
        for key in keys {
            if let bytes = read(key, connection: connection), let value = SensorDecoding.temperature(bytes) {
                temperatureKey = key
                return value
            }
        }
        return nil
    }

    func fanRPM() -> Double? {
        lock.lock()
        defer { lock.unlock() }
        guard let connection = open(), let bytes = read(SensorDecoding.fanKey, connection: connection) else { return nil }
        return SensorDecoding.fanSpeed(bytes)
    }
}
