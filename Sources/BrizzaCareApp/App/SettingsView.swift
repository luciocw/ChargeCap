import BrizzaCore
import ServiceManagement
import SwiftUI

/// Ajustes (⌘,). Poucas opções, todas com explicação.
struct SettingsView: View {
    @EnvironmentObject private var state: AppState
    @EnvironmentObject private var battery: BatteryModel
    @AppStorage("mostrarDetalhes") private var showsDetails = false
    @State private var confirmingRemoval = false

    var body: some View {
        SettingsContent(scheduled: state.scheduled, showsDetails: $showsDetails, confirmingRemoval: $confirmingRemoval)
            .frame(width: 480)
            .padding(24)
    }
}

private struct SettingsContent: View {
    @EnvironmentObject private var battery: BatteryModel
    @ObservedObject var scheduled: ScheduledCare
    @Binding var showsDetails: Bool
    @Binding var confirmingRemoval: Bool
    @State private var showsInDock = AppPresence.showsInDock

    var body: some View {
        Form {
            Section("Geral") {
                Toggle("Abrir o Brizza Care ao ligar o Mac", isOn: Binding(
                    get: { battery.launchesAtLogin },
                    set: { battery.setLaunchesAtLogin($0) }
                ))
                Toggle("Mostrar o Brizza Care no Dock", isOn: Binding(
                    get: { showsInDock },
                    set: {
                        showsInDock = $0
                        AppPresence.setShowsInDock($0)
                    }
                ))
                Text("Desligado, o Brizza Care fica só na barra de menus e trabalha em segundo plano. A janela completa abre por lá.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Toggle("Sempre mostrar detalhes técnicos", isOn: $showsDetails)
                Text("Mostra caminhos de arquivos e números técnicos já abertos em todas as telas.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Section("Cuidado automático") {
                Toggle("Limpeza automática toda semana", isOn: $scheduled.isAutoCleanEnabled)
                Text("Só itens seguros (temporários e registros). Avisa quando terminar e pode ser desfeita pelo Histórico.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Toggle("Resumo semanal por notificação", isOn: $scheduled.isWeeklyReportEnabled)
            }
            Section("Acesso") {
                HStack {
                    Text(SystemInfo.hasFullDiskAccess ? "Acesso Total ao Disco liberado" : "Acesso Total ao Disco não liberado")
                    Spacer()
                    Button("Abrir Ajustes") { SystemInfo.openFullDiskAccessSettings() }
                }
                HStack {
                    Text(HelperClient.isInstalled ? "Serviço do Brizza Care ativo" : "Serviço do Brizza Care não ativado")
                    Spacer()
                    Button(HelperClient.isInstalled ? "Reinstalar" : "Ativar") { battery.installService() }
                        .disabled(battery.isWorking)
                }
                if HelperClient.isInstalled {
                    Button("Remover o serviço do Brizza Care…", role: .destructive) { confirmingRemoval = true }
                }
            }
        }
        .formStyle(.grouped)
        .confirmationDialog("Remover o serviço do Brizza Care?", isPresented: $confirmingRemoval) {
            Button("Remover", role: .destructive) { battery.uninstallService() }
        } message: {
            Text("A bateria volta a carregar até 100% e as limpezas do sistema param de funcionar até você ativar de novo.")
        }
    }
}
