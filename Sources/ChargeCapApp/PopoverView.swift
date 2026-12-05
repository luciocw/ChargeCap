import AppKit
import ChargeCapCore
import SwiftUI

/// Janela que abre ao clicar no ícone da barra de menus.
struct PopoverView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch model.serviceState {
            case .notInstalled:
                OnboardingView()
            case .starting, .running, .notResponding:
                MainView()
            }

            if let message = model.errorMessage {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .padding(.top, 10)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider().padding(.vertical, 10)

            HStack {
                Spacer()
                Button("Sair do ChargeCap") { NSApp.terminate(nil) }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .frame(width: 300)
    }
}

// MARK: - Primeira vez

private struct OnboardingView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: "battery.75")
                .font(.system(size: 28))
                .foregroundStyle(.green)

            Text("Proteja sua bateria")
                .font(.title3.weight(.semibold))

            Text("O ChargeCap para de carregar em 80% para a bateria durar mais. Ele precisa da sua senha uma única vez para ser ativado.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                model.installService()
            } label: {
                Text(model.isWorking ? "Ativando…" : "Ativar proteção")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(model.isWorking)

            OptimizedChargingTip()
        }
    }
}

// MARK: - Tela principal

private struct MainView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            StatusHeader()

            if model.serviceState == .notResponding {
                ServiceWarning()
            } else if let daemonError = model.status?.lastError {
                WarningBox(message: daemonError)
            }

            if !model.settings.isEnabled {
                PausedNotice()
            } else if let calibration = model.activeCalibration {
                CalibrationCard(request: calibration)
            } else {
                LimitPicker()
                TopUpButton()
            }

            Divider()

            BatteryDetails()

            DisclosureGroup("Mais opções") {
                MoreOptionsView()
                    .padding(.top, 8)
            }
            .font(.callout)
        }
    }
}

private struct StatusHeader: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        let mode = model.status?.mode
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(model.battery.map { "\($0.percent)%" } ?? "—")
                    .font(.system(size: 32, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                Text(mode == nil && model.status?.lastError != nil
                     ? "Indisponível"
                     : StatusPresenter.title(mode: mode, settings: model.settings))
                    .font(.callout.weight(.medium))
                    .foregroundStyle(color(for: StatusPresenter.tone(for: mode)))
            }
            Text(StatusPresenter.subtitle(mode: mode, settings: model.settings, isPluggedIn: model.battery?.isPluggedIn))
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private func color(for tone: StatusTone) -> Color {
        switch tone {
        case .neutral: return .secondary
        case .charging: return .blue
        case .protected: return .green
        case .boosting: return .orange
        case .attention: return .orange
        }
    }
}

private struct ServiceWarning: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        WarningBox(message: "A proteção não está respondendo.") {
            Button(model.isWorking ? "Reativando…" : "Reativar") { model.installService() }
                .disabled(model.isWorking)
        }
    }
}

/// Caixa de aviso laranja, com uma ação opcional.
private struct WarningBox<Action: View>: View {
    let message: String
    let action: Action

    init(message: String, @ViewBuilder action: () -> Action) {
        self.message = message
        self.action = action()
    }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle")
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 6) {
                Text(message)
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
                action
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
    }
}

extension WarningBox where Action == EmptyView {
    init(message: String) {
        self.init(message: message) { EmptyView() }
    }
}

/// Com a proteção pausada, o caminho de volta fica à vista, e não escondido em "Mais opções".
private struct PausedNotice: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("O Mac vai carregar até 100% enquanto a proteção estiver pausada.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                model.setProtectionEnabled(true)
            } label: {
                Text("Retomar proteção")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
    }
}

private struct LimitPicker: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Carregar até")
                .font(.footnote)
                .foregroundStyle(.secondary)

            HStack(spacing: 6) {
                ForEach(ChargeSettings.presetLimits, id: \.self) { limit in
                    PresetButton(limit: limit, isSelected: model.settings.chargeLimit == limit) {
                        model.selectLimit(limit)
                    }
                }
            }

            Text(StatusPresenter.presetHint(for: model.settings.chargeLimit))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

private struct PresetButton: View {
    let limit: Int
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text("\(limit)%")
                .font(.callout.weight(isSelected ? .semibold : .regular))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 7)
                        .fill(isSelected ? Color.accentColor.opacity(0.15) : Color.primary.opacity(0.05))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 7)
                        .strokeBorder(isSelected ? Color.accentColor : .clear, lineWidth: 1.5)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Carregar até \(limit) por cento")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct TopUpButton: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        if model.isTopUpActive {
            Button {
                model.cancelTopUp()
            } label: {
                Label("Cancelar carga completa", systemImage: "xmark")
                    .frame(maxWidth: .infinity)
            }
            .controlSize(.large)
        } else if model.settings.chargeLimit < 100 {
            Button {
                model.requestTopUp()
            } label: {
                Label("Carregar até 100% agora", systemImage: "bolt")
                    .frame(maxWidth: .infinity)
            }
            .controlSize(.large)
            .help("Carrega até 100% uma vez, por exemplo antes de uma viagem. Depois volta ao seu limite.")
        }
    }
}

private struct BatteryDetails: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(spacing: 8) {
            DetailRow(icon: "heart", title: "Saúde da bateria", value: StatusPresenter.healthText(for: model.battery))
            DetailRow(icon: "arrow.triangle.2.circlepath", title: "Ciclos", value: StatusPresenter.cyclesText(for: model.battery))
            DetailRow(
                icon: "thermometer.medium",
                title: "Temperatura",
                value: StatusPresenter.temperatureText(for: model.battery),
                isHighlighted: StatusPresenter.isHot(model.battery)
            )
            if StatusPresenter.isHot(model.battery) {
                Text("Bateria quente. Use o Mac numa superfície rígida e ventilada.")
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

private struct DetailRow: View {
    let icon: String
    let title: String
    let value: String
    var isHighlighted = false

    var body: some View {
        HStack {
            Label(title, systemImage: icon)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .monospacedDigit()
                .foregroundStyle(isHighlighted ? Color.orange : Color.primary)
        }
        .font(.callout)
    }
}

// MARK: - Mais opções

private struct MoreOptionsView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            customLimit

            restMode

            Divider()

            CalibrationSection()

            Divider()

            Toggle("Proteção ativa", isOn: Binding(
                get: { model.settings.isEnabled },
                set: { model.setProtectionEnabled($0) }
            ))

            Toggle("Abrir ao iniciar o Mac", isOn: Binding(
                get: { model.launchesAtLogin },
                set: { model.setLaunchesAtLogin($0) }
            ))

            OptimizedChargingTip()

            Button(role: .destructive) {
                model.uninstallService()
            } label: {
                Text("Remover a proteção do Mac")
            }
            .buttonStyle(.borderless)
            .disabled(model.isWorking)
            .help("Desinstala o serviço e volta o Mac a carregar até 100%.")
        }
        .toggleStyle(.switch)
        .controlSize(.small)
    }

    private var customLimit: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Limite personalizado")
                Spacer()
                Text("\(model.settings.chargeLimit)%").monospacedDigit()
            }
            Slider(
                value: Binding(
                    get: { Double(model.settings.chargeLimit) },
                    set: { model.selectLimit(Int($0.rounded())) }
                ),
                in: Double(ChargeSettings.limitRange.lowerBound)...Double(ChargeSettings.limitRange.upperBound),
                step: 5
            )
        }
        .disabled(!model.settings.isEnabled)
    }

    private var restMode: some View {
        let limit = model.settings.chargeLimit
        let highestRecharge = limit - ChargeSettings.minimumRestGap
        return VStack(alignment: .leading, spacing: 4) {
            Toggle("Modo repouso", isOn: Binding(
                get: { model.settings.isRestModeEnabled },
                set: { model.setRestMode($0) }
            ))
            Text("Depois de chegar ao limite, só volta a carregar quando cair abaixo do valor escolhido. Evita pequenas recargas seguidas.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if model.settings.isRestModeEnabled && limit < 100 {
                Stepper(
                    "Recarregar abaixo de \(model.settings.rechargeBelow)%",
                    value: Binding(
                        get: { model.settings.rechargeBelow },
                        set: { model.setRechargeBelow($0) }
                    ),
                    in: ChargeSettings.lowestRecharge...max(ChargeSettings.lowestRecharge, highestRecharge),
                    step: 5
                )
            }
        }
        .disabled(!model.settings.isEnabled || limit == 100)
    }
}

/// O "Carregamento otimizado" do macOS pode brigar com o limite. Mostra como desligar.
private struct OptimizedChargingTip: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Dica: desligue o \"Carregamento otimizado\" em Ajustes > Bateria > Saúde da Bateria para não ter conflito.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button("Abrir ajustes de bateria") { model.openBatterySettings() }
                .buttonStyle(.link)
                .font(.caption)
        }
    }
}

// MARK: - Calibração

/// Substitui os controles de limite enquanto a calibração está em andamento.
private struct CalibrationCard: View {
    @EnvironmentObject private var model: AppModel
    let request: CalibrationRequest

    private var steps: [(phase: CalibrationPhase, title: String)] {
        [
            (.draining, "Descer até \(CalibrationRules.lowPoint)%"),
            (.charging, "Carregar até 100%"),
            (.holding, "Manter 1 hora na tomada"),
        ]
    }

    var body: some View {
        let current = model.calibrationPhase ?? .draining
        let currentIndex = steps.firstIndex { $0.phase == current } ?? 0

        VStack(alignment: .leading, spacing: 10) {
            Text("Calibração da bateria")
                .font(.callout.weight(.semibold))

            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                    HStack(spacing: 8) {
                        Image(systemName: icon(for: index, current: currentIndex))
                            .foregroundStyle(index <= currentIndex ? Color.accentColor : Color.secondary)
                            .frame(width: 16)
                        Text(step.title)
                            .font(.callout.weight(index == currentIndex ? .medium : .regular))
                            .foregroundStyle(index <= currentIndex ? Color.primary : Color.secondary)
                    }
                }
            }

            if let note = dischargeNote(current: current) {
                Text(note)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button("Cancelar calibração") { model.cancelCalibration() }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .font(.caption)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
    }

    private func icon(for index: Int, current: Int) -> String {
        if index < current { return "checkmark.circle.fill" }
        if index == current { return "circle.inset.filled" }
        return "circle"
    }

    private func dischargeNote(current: CalibrationPhase) -> String? {
        guard current == .draining, request.triesForcedDischarge else { return nil }
        switch model.status?.forcedDischargeSupport {
        case .works:
            return "Descendo sem tirar o cabo."
        case .unsupported:
            return "Este Mac não aceita descarregar com o cabo ligado. Tire o cabo para continuar."
        case .unknown, .none:
            return "Testando se este Mac descarrega com o cabo ligado. Se não der certo em 2 minutos, o app pede para tirar o cabo."
        }
    }
}

/// Entrada da calibração em "Mais opções".
private struct CalibrationSection: View {
    @EnvironmentObject private var model: AppModel
    @State private var isExpanded = false
    @State private var triesForcedDischarge = true

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Calibrar bateria")
                Spacer()
                if model.activeCalibration == nil {
                    Button(isExpanded ? "Fechar" : "Começar…") { isExpanded.toggle() }
                        .buttonStyle(.borderless)
                } else {
                    Text("Em andamento").foregroundStyle(.secondary)
                }
            }

            Text(StatusPresenter.lastCalibrationText(model.lastCalibrationFinishedAt))
                .font(.caption)
                .foregroundStyle(.secondary)

            if isExpanded && model.activeCalibration == nil {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Ajusta o percentual mostrado. A bateria desce até \(CalibrationRules.lowPoint)%, carrega até 100% e fica 1 hora na tomada. Leva algumas horas; use no máximo uma vez por mês.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    Toggle("Tentar descer sem tirar o cabo (experimental)", isOn: $triesForcedDischarge)

                    Button {
                        model.startCalibration(triesForcedDischarge: triesForcedDischarge)
                        isExpanded = false
                    } label: {
                        Text("Começar calibração").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                }
            }

            Toggle("Lembrete mensal", isOn: Binding(
                get: { model.calibrationRemindersEnabled },
                set: { model.setCalibrationReminders($0) }
            ))
        }
        .disabled(!model.settings.isEnabled)
    }
}
