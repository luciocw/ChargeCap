import AppKit
import BrizzaCore
import SwiftUI

/// Janelinha da barra de menus: monitor, bateria e o atalho para liberar espaço.
struct MenuBarView: View {
    @EnvironmentObject private var state: AppState
    @EnvironmentObject private var battery: BatteryModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        MenuBarContent(monitor: state.monitor, cleanup: state.cleanup) {
            AppPresence.bringToFront()
            openWindow(id: "main")
        }
        .onAppear { state.monitor.start() }
        .onDisappear { state.monitor.stop() }
    }
}

private struct MenuBarContent: View {
    @EnvironmentObject private var state: AppState
    @EnvironmentObject private var battery: BatteryModel
    @ObservedObject var monitor: MonitorModel
    @ObservedObject var cleanup: CleanupModel
    var openApp: () -> Void
    @State private var freedMessage: String?
    @State private var isCleaning = false

    var body: some View {
        let snapshot = monitor.snapshot
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                IconTile(systemName: "heart.fill", color: Theme.inkFixed, size: 26)
                    .background(Theme.aqua, in: RoundedRectangle(cornerRadius: 8))
                Text("Brizza Care").font(.system(size: 14, weight: .heavy)).foregroundStyle(.white)
                Spacer()
                Text(statusText)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.aqua)
            }
            .padding(12)
            .background(Theme.inkFixed, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                Tile(title: "CPU", value: Formatting.percent(snapshot.cpuUsage), tint: Theme.aquaTint) {
                    Sparkline(values: monitor.cpuHistory.values).frame(height: 22)
                }
                Tile(title: "Memória", value: Formatting.bytes(Int64(snapshot.memory.used)), tint: Theme.sunTint) {
                    Sparkline(values: monitor.memoryHistory.values).frame(height: 22)
                }
                Tile(title: "Disco livre", value: Formatting.bytes(snapshot.diskAvailable), tint: Theme.coralTint) {
                    GrowingBar(fraction: snapshot.diskUsedFraction, height: 6).padding(.vertical, 8)
                }
                Tile(title: "Temperatura", value: snapshot.cpuTemperature.map { "\(Int($0.rounded())) °C" } ?? "—", tint: Theme.skyTint) {
                    Text(snapshot.fanRPM.map { "Ventoinha \(Int($0)) rpm" } ?? " ")
                        .font(.system(size: 11))
                        .frame(height: 22)
                }
            }

            if state.hasBattery {
                BatteryMini()
            }

            Button {
                Task {
                    isCleaning = true
                    let freed = await cleanup.cleanSafeItems(title: "Liberar espaço", rescan: true)
                    freedMessage = freed > 0 ? "\(Formatting.bytes(freed)) liberados" : "Nada para limpar agora"
                    isCleaning = false
                }
            } label: {
                Text(isCleaning ? "Limpando…" : (freedMessage ?? "Liberar espaço agora"))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(isCleaning)

            HStack {
                Button("Abrir o Brizza Care", action: openApp).buttonStyle(LinkButtonStyle())
                Spacer()
                Button("Ajustes") { AppPresence.openSettings() }
                    .buttonStyle(.plain)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.secondaryText)
                Button("Sair") { NSApp.terminate(nil) }
                    .buttonStyle(.plain)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.secondaryText)
            }
            .padding(.horizontal, 4)
        }
        .padding(14)
        .frame(width: 340)
    }

    private var statusText: String {
        if case .done = cleanup.phase, let freedMessage { return freedMessage }
        return "Tudo certo"
    }
}

private struct Tile<Accessory: View>: View {
    let title: String
    let value: String
    let tint: Color
    @ViewBuilder var accessory: Accessory

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.secondaryText)
            Text(value).font(.system(size: 20, weight: .heavy)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
            accessory
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

private struct BatteryMini: View {
    @EnvironmentObject private var model: BatteryModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Bateria").font(.system(size: 13, weight: .bold))
                Spacer()
                Text("\(model.battery.map { "\($0.percent)%" } ?? "—") · \(StatusPresenter.title(mode: model.status?.mode, settings: model.settings))")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.heroSecondaryText)
            }
            if model.serviceState == .notInstalled {
                Button("Ativar proteção") { model.installService() }
                    .buttonStyle(SecondaryButtonStyle())
            } else {
                HStack(spacing: 8) {
                    ForEach([80, 90, 100], id: \.self) { limit in
                        Button {
                            model.selectLimit(limit)
                        } label: {
                            Text("\(limit)%")
                                .font(.system(size: 13, weight: .bold))
                                .frame(maxWidth: .infinity, minHeight: 32)
                                .foregroundStyle(model.settings.chargeLimit == limit ? Theme.inkFixed : .white)
                                .background(
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .fill(model.settings.chargeLimit == limit ? Theme.sun : Color.white.opacity(0.08))
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Limite de \(limit)%")
                    }
                }
                if model.settings.chargeLimit < 100 {
                    Button(model.isTopUpActive ? "Cancelar carga até 100%" : "Carregar até 100% uma vez") {
                        if model.isTopUpActive { model.cancelTopUp() } else { model.requestTopUp() }
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.aqua)
                }
            }
        }
        .foregroundStyle(.white)
        .padding(14)
        .background(Theme.inkFixed, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
