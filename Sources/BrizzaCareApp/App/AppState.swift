import Foundation
import BrizzaCore

/// Junta os módulos e o que a janela mostra.
@MainActor
final class AppState: ObservableObject {
    enum Section: String, CaseIterable, Identifiable {
        case scan, cleanup, diskMap, uninstaller, monitor, startup, maintenance, security, battery, history

        var id: String { rawValue }

        var title: String {
            switch self {
            case .scan: return "Scan inteligente"
            case .cleanup: return "Limpeza"
            case .diskMap: return "Mapa do disco"
            case .uninstaller: return "Desinstalador"
            case .monitor: return "Monitor"
            case .startup: return "Inicialização"
            case .maintenance: return "Manutenção"
            case .security: return "Segurança"
            case .battery: return "Bateria"
            case .history: return "Histórico"
            }
        }

        var symbol: String {
            switch self {
            case .scan: return "sparkles"
            case .cleanup: return "trash"
            case .diskMap: return "chart.bar.doc.horizontal"
            case .uninstaller: return "shippingbox"
            case .monitor: return "waveform.path.ecg"
            case .startup: return "power"
            case .maintenance: return "wrench.and.screwdriver"
            case .security: return "checkmark.shield"
            case .battery: return "battery.75"
            case .history: return "clock.arrow.circlepath"
            }
        }
    }

    private static let onboardingKey = "boasVindasConcluidas"

    @Published var section: Section = .scan
    @Published var showsOnboarding: Bool
    /// O serviço instalado é de uma versão anterior do app e precisa ser atualizado.
    @Published private(set) var helperNeedsUpdate = false
    /// O serviço está instalado mas não respondeu.
    @Published private(set) var helperNotResponding = false

    let hasBattery = SystemInfo.hasInternalBattery
    let notifier = Notifier()
    let history: HistoryModel
    let battery: BatteryModel
    let monitor: MonitorModel
    let cleanup: CleanupModel
    let uninstaller: UninstallerModel
    let startup: StartupModel
    let maintenance: MaintenanceModel
    let security: SecurityModel
    let smartScan: SmartScanModel
    let diskMap: DiskMapModel
    let scheduled: ScheduledCare

    init() {
        UserPaths().migrateLegacyFolderIfNeeded()
        let history = HistoryModel()
        let battery = BatteryModel()
        let monitor = MonitorModel()
        let cleanup = CleanupModel(history: history)
        let security = SecurityModel()
        self.history = history
        self.battery = battery
        self.monitor = monitor
        self.cleanup = cleanup
        self.security = security
        uninstaller = UninstallerModel(history: history)
        startup = StartupModel(history: history)
        maintenance = MaintenanceModel(history: history)
        smartScan = SmartScanModel(cleanup: cleanup, security: security, monitor: monitor, battery: battery)
        diskMap = DiskMapModel()
        scheduled = ScheduledCare(cleanup: cleanup, history: history, battery: battery, notifier: notifier)
        showsOnboarding = !UserDefaults.standard.bool(forKey: Self.onboardingKey)
    }

    var sections: [Section] {
        Section.allCases.filter { $0 != .battery || hasBattery }
    }

    func start() {
        battery.start()
        scheduled.start()
        Task { await checkHelperVersion() }
    }

    func checkHelperVersion() async {
        guard HelperClient.isInstalled else {
            helperNeedsUpdate = false
            return
        }
        let version = await HelperClient.protocolVersion()
        helperNotResponding = version == nil
        helperNeedsUpdate = version != AppIdentity.helperProtocolVersion
    }

    func updateHelper() {
        battery.installService()
        Task {
            try? await Task.sleep(for: .seconds(4))
            await checkHelperVersion()
        }
    }

    func finishOnboarding() {
        UserDefaults.standard.set(true, forKey: Self.onboardingKey)
        showsOnboarding = false
        // Quem usa só pela barra de menus quer o app sempre pronto depois de ligar o Mac.
        if !AppPresence.showsInDock, !battery.launchesAtLogin {
            battery.setLaunchesAtLogin(true)
        }
    }

    /// Texto curto do Mac para o rodapé da barra lateral.
    var macDescription: String {
        "\(SystemInfo.modelName) · \(SystemInfo.chipDescription)\n\(SystemInfo.systemVersion)"
    }
}
