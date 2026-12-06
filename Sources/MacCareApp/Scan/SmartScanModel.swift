import Foundation
import MacCareCore

/// O botão principal: escaneia tudo de uma vez e resolve o que é seguro.
@MainActor
final class SmartScanModel: ObservableObject {
    enum Phase: Equatable {
        case notStarted
        case scanning
        case finished
        case resolving
        case resolved(freed: Int64)
    }

    @Published private(set) var phase: Phase = .notStarted
    @Published private(set) var summary: ScanSummary?
    @Published private(set) var finishedAt: Date?

    private let cleanup: CleanupModel
    private let security: SecurityModel
    private let monitor: MonitorModel
    private let battery: BatteryModel

    init(cleanup: CleanupModel, security: SecurityModel, monitor: MonitorModel, battery: BatteryModel) {
        self.cleanup = cleanup
        self.security = security
        self.monitor = monitor
        self.battery = battery
    }

    func scan() async {
        guard phase != .scanning, phase != .resolving else { return }
        phase = .scanning
        async let cleanupScan: Void = cleanup.scan()
        async let securityScan: Void = security.refresh()
        async let snapshot = monitor.sampleOnce()
        let (_, _, reading) = await (cleanupScan, securityScan, snapshot)
        summary = ScanSummary(
            cleanableBytes: cleanup.safeSize,
            securityWarnings: security.warnings.count,
            diskFreeFraction: reading.diskTotal > 0 ? reading.diskFreeFraction : nil,
            memoryUsedFraction: reading.memory.total > 0 ? reading.memory.usedFraction : nil,
            batteryHealthPercent: battery.battery?.healthPercent
        )
        finishedAt = Date()
        phase = .finished
    }

    /// Aplica só o que é seguro por padrão: limpeza das regras marcadas como seguras.
    func resolve() async {
        guard phase == .finished else { return }
        phase = .resolving
        let freed = await cleanup.cleanSafeItems(title: "Scan inteligente")
        if let summary {
            self.summary = ScanSummary(
                cleanableBytes: 0,
                securityWarnings: summary.securityWarnings,
                diskFreeFraction: summary.diskFreeFraction,
                memoryUsedFraction: summary.memoryUsedFraction,
                batteryHealthPercent: summary.batteryHealthPercent
            )
        }
        phase = .resolved(freed: freed)
    }
}
