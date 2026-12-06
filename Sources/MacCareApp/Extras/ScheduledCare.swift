import Foundation
import MacCareCore

/// Limpeza automática semanal (só itens seguros) e relatório semanal por notificação.
@MainActor
final class ScheduledCare: ObservableObject {
    private enum Key {
        static let autoClean = "limpezaAutomaticaSemanal"
        static let weeklyReport = "relatorioSemanal"
        static let lastAutoClean = "ultimaLimpezaAutomatica"
        static let lastReport = "ultimoRelatorio"
    }

    static let interval: TimeInterval = 7 * 86_400

    @Published var isAutoCleanEnabled: Bool {
        didSet { defaults.set(isAutoCleanEnabled, forKey: Key.autoClean) }
    }
    @Published var isWeeklyReportEnabled: Bool {
        didSet { defaults.set(isWeeklyReportEnabled, forKey: Key.weeklyReport) }
    }

    private let defaults = UserDefaults.standard
    private let cleanup: CleanupModel
    private let history: HistoryModel
    private let battery: BatteryModel
    private let notifier: Notifier
    private var task: Task<Void, Never>?

    init(cleanup: CleanupModel, history: HistoryModel, battery: BatteryModel, notifier: Notifier) {
        self.cleanup = cleanup
        self.history = history
        self.battery = battery
        self.notifier = notifier
        isAutoCleanEnabled = UserDefaults.standard.bool(forKey: Key.autoClean)
        isWeeklyReportEnabled = UserDefaults.standard.object(forKey: Key.weeklyReport) as? Bool ?? true
    }

    var lastAutoClean: Date? { defaults.object(forKey: Key.lastAutoClean) as? Date }

    /// Confere a cada hora se chegou a vez. Funciona enquanto o app estiver aberto (fica na barra de menus).
    func start() {
        guard task == nil else { return }
        task = Task { [weak self] in
            try? await Task.sleep(for: .seconds(120))
            while !Task.isCancelled {
                await self?.checkDue(now: Date())
                try? await Task.sleep(for: .seconds(3600))
            }
        }
    }

    func checkDue(now: Date) async {
        if isAutoCleanEnabled, isDue(Key.lastAutoClean, now: now) {
            defaults.set(now, forKey: Key.lastAutoClean)
            await cleanup.scan()
            let freed = await cleanup.cleanSafeItems(title: "Limpeza automática")
            if freed > 0 {
                notifier.send(
                    title: "Limpeza da semana feita",
                    body: "\(Formatting.bytes(freed)) liberados. Dá para desfazer pelo Histórico."
                )
            }
        }
        if isWeeklyReportEnabled, isDue(Key.lastReport, now: now) {
            if defaults.object(forKey: Key.lastReport) != nil {
                notifier.send(title: "Seu Mac nesta semana", body: weeklyReport(now: now))
            }
            defaults.set(now, forKey: Key.lastReport)
        }
    }

    private func isDue(_ key: String, now: Date) -> Bool {
        guard let last = defaults.object(forKey: key) as? Date else { return true }
        return now.timeIntervalSince(last) >= Self.interval
    }

    func weeklyReport(now: Date) -> String {
        let weekAgo = now.addingTimeInterval(-Self.interval)
        let freed = history.entries
            .filter { $0.date >= weekAgo && ($0.kind == .cleanup || $0.kind == .uninstall) }
            .reduce(0) { $0 + $1.bytesFreed }
        var parts = ["\(Formatting.bytes(freed)) liberados"]
        if let health = battery.battery?.healthPercent {
            parts.append("bateria com \(health)% da capacidade")
        }
        if let free = SystemReaders.disk().map({ $0.1 }) {
            parts.append("\(Formatting.bytes(free)) livres no disco")
        }
        return parts.joined(separator: ", ") + "."
    }
}
