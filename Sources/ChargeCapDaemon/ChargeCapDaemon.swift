import ChargeCapCore
import Foundation

/// Serviço que roda como root (via launchd) e mantém o teto de carga na SMC.
///
/// Uso:
///   chargecapd           roda em loop (é assim que o launchd chama)
///   chargecapd --reset   volta o Mac ao padrão de fábrica e sai (usado na desinstalação)
@main
enum ChargeCapDaemon {
    static let tickInterval: Duration = .seconds(5)

    static func main() async {
        let arguments = CommandLine.arguments.dropFirst()

        if arguments.contains("--reset") {
            exit(resetToFactory() ? EXIT_SUCCESS : EXIT_FAILURE)
        }

        guard getuid() == 0 else {
            logMessage("chargecapd precisa rodar como root")
            exit(EXIT_FAILURE)
        }

        let smc: SMCClient
        do {
            smc = try SMCClient()
        } catch {
            logMessage("Não foi possível abrir a SMC: \(error)")
            exit(EXIT_FAILURE)
        }

        // Segurança: nunca começa com o carregador ignorado (ex.: depois de uma queda).
        try? smc.writeForceDischarge(false)
        installTerminationHandlers()

        prepareSharedDirectory()
        var loop = ControlLoop(smc: smc, store: SharedStore())
        logMessage("chargecapd iniciado")

        while true {
            loop.tick(now: Date())
            try? await Task.sleep(for: tickInterval)
        }
    }

    /// Ao desligar o Mac ou parar o serviço, devolve o carregador ao normal.
    /// O teto de carga (BCLM) é mantido de propósito.
    private static func installTerminationHandlers() {
        let queue = DispatchQueue(label: "chargecapd.signals")
        for signalNumber in [SIGTERM, SIGINT] {
            signal(signalNumber, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: signalNumber, queue: queue)
            source.setEventHandler {
                if let smc = try? SMCClient() {
                    try? smc.writeForceDischarge(false)
                }
                logMessage("chargecapd encerrado")
                exit(EXIT_SUCCESS)
            }
            source.resume()
            terminationSources.append(source)
        }
    }

    /// Mantém as fontes de sinal vivas enquanto o processo roda.
    private static var terminationSources: [DispatchSourceSignal] = []

    private static func resetToFactory() -> Bool {
        do {
            let smc = try SMCClient()
            try? smc.writeForceDischarge(false)
            try smc.writeChargeLimit(ChargePolicy.factoryChargeLimit)
            logMessage("Mac restaurado ao padrão de fábrica (carga até 100%)")
            return true
        } catch {
            logMessage("Falha ao restaurar o padrão: \(error)")
            return false
        }
    }

    /// Garante a pasta compartilhada: dono root, grupo admin, 775.
    private static func prepareSharedDirectory() {
        let path = SharedPaths.directory.path
        let manager = FileManager.default
        do {
            try manager.createDirectory(atPath: path, withIntermediateDirectories: true)
            try manager.setAttributes(
                [.groupOwnerAccountName: "admin", .posixPermissions: 0o775],
                ofItemAtPath: path
            )
        } catch {
            logMessage("Falha ao preparar \(path): \(error)")
        }
    }
}

/// Um ciclo: lê bateria e configurações, decide, grava na SMC se mudou e publica o status.
struct ControlLoop {
    /// Quanto esperar a bateria começar a descarregar antes de concluir que o Mac não aceita CH0I.
    static let forcedDischargeProbeTime: TimeInterval = 120

    let smc: SMCClient
    let store: SharedStore
    private var completedTopUpID: UUID?
    private var topUpOutcome: TopUpOutcome?
    private var calibration: CalibrationProgress?
    private var forcedDischargeSupport: ForcedDischargeSupport
    private var isForceDischargeActive = false
    private var forcedDischargeSince: Date?

    init(smc: SMCClient, store: SharedStore) {
        self.smc = smc
        self.store = store
        // Retoma o que foi registrado antes, mesmo depois de reiniciar o Mac.
        let previous = try? store.loadStatus()
        completedTopUpID = previous?.completedTopUpID
        topUpOutcome = previous?.topUpOutcome
        calibration = previous?.calibration
        forcedDischargeSupport = previous?.forcedDischargeSupport ?? .unknown
    }

    mutating func tick(now: Date) {
        var lastError: String?

        let settings: ChargeSettings
        do {
            settings = try store.loadSettings() ?? .default
        } catch {
            settings = .default
            lastError = "As configurações estavam corrompidas. Usando 80% até você escolher de novo."
            logMessage("settings.json ilegível: \(error)")
        }

        let battery: BatterySnapshot
        do {
            battery = try BatteryReader.read()
        } catch {
            setForceDischarge(false, now: now)
            publish(battery: nil, applied: nil, mode: nil, error: "Este Mac não tem bateria interna.", now: now)
            return
        }

        let current: Int?
        do {
            current = try smc.readChargeLimit()
        } catch let error as SMCError where error.isKeyNotFound {
            publish(
                battery: battery,
                applied: nil,
                mode: nil,
                error: "Este Mac não permite limitar a carga por aqui. O ChargeCap funciona em MacBooks Intel.",
                now: now
            )
            return
        } catch {
            current = nil
            logMessage("Falha ao ler o teto atual: \(error)")
        }

        updateForcedDischargeSupport(battery: battery, now: now)

        let decision = ChargePolicy.decide(PolicyInput(
            settings: settings,
            battery: battery,
            previousSMCChargeLimit: current,
            completedTopUpID: completedTopUpID,
            calibration: calibration,
            forcedDischargeSupport: forcedDischargeSupport,
            now: now
        ))
        completedTopUpID = decision.completedTopUpID
        if let outcome = decision.topUpOutcome {
            topUpOutcome = outcome
            logMessage("Carga única encerrada: \(outcome.rawValue)")
        }
        if decision.calibration?.phase != calibration?.phase, let phase = decision.calibration?.phase {
            logMessage("Calibração: \(phase.rawValue)")
        }
        calibration = decision.calibration

        // Grava só quando difere. Se o macOS sobrescrever o valor, o próximo ciclo corrige.
        var applied = current
        if current != decision.smcChargeLimit {
            do {
                try smc.writeChargeLimit(decision.smcChargeLimit)
                applied = decision.smcChargeLimit
                logMessage("Teto de carga: \(decision.smcChargeLimit)% (\(decision.mode.rawValue))")
            } catch {
                lastError = "Não foi possível aplicar o limite. Tentando de novo em instantes."
                logMessage("Falha ao gravar o teto: \(error)")
            }
        }

        setForceDischarge(decision.forceDischarge, now: now)

        publish(battery: battery, applied: applied, mode: decision.mode, error: lastError, now: now)
    }

    /// Descobre se este Mac respeita a chave CH0I: com ela ligada, a bateria deve descarregar.
    private mutating func updateForcedDischargeSupport(battery: BatterySnapshot, now: Date) {
        guard isForceDischargeActive, forcedDischargeSupport == .unknown, let since = forcedDischargeSince else { return }
        if battery.isDischarging {
            forcedDischargeSupport = .works
            logMessage("Descarga com o cabo ligado funciona neste Mac")
        } else if now.timeIntervalSince(since) >= Self.forcedDischargeProbeTime {
            forcedDischargeSupport = .unsupported
            logMessage("Descarga com o cabo ligado não funciona neste Mac; usando o modo manual")
            setForceDischarge(false, now: now)
        }
    }

    private mutating func setForceDischarge(_ isEnabled: Bool, now: Date) {
        guard isEnabled != isForceDischargeActive else { return }
        do {
            try smc.writeForceDischarge(isEnabled)
            isForceDischargeActive = isEnabled
            forcedDischargeSince = isEnabled ? now : nil
            logMessage(isEnabled ? "Carregador ignorado (calibração)" : "Carregador de volta ao normal")
        } catch let error as SMCError where error.isKeyNotFound {
            isForceDischargeActive = false
            forcedDischargeSince = nil
            if isEnabled {
                forcedDischargeSupport = .unsupported
                logMessage("Este Mac não tem a chave CH0I; usando o modo manual")
            }
        } catch {
            logMessage("Falha ao mudar o uso do carregador: \(error)")
        }
    }

    private func publish(battery: BatterySnapshot?, applied: Int?, mode: ChargeMode?, error: String?, now: Date) {
        let status = DaemonStatus(
            updatedAt: now,
            battery: battery,
            appliedChargeLimit: applied,
            mode: mode,
            completedTopUpID: completedTopUpID,
            topUpOutcome: topUpOutcome,
            calibration: calibration,
            forcedDischargeSupport: forcedDischargeSupport,
            lastError: error
        )
        do {
            try store.saveStatus(status)
        } catch {
            logMessage("Falha ao gravar status: \(error)")
        }
    }
}

func logMessage(_ message: String) {
    let line = "[\(ISO8601DateFormatter().string(from: Date()))] \(message)\n"
    FileHandle.standardError.write(Data(line.utf8))
}
