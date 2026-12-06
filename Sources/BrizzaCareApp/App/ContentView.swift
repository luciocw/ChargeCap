import SwiftUI

/// Janela principal: barra lateral verde-água e a tela escolhida.
struct ContentView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        HStack(spacing: 0) {
            Sidebar()
            Divider().opacity(0)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if state.helperNeedsUpdate {
                        HelperUpdateBanner()
                    }
                    detail
                }
                    .padding(.horizontal, 32)
                    .padding(.vertical, 28)
                    .frame(maxWidth: 1000, alignment: .topLeading)
                    .frame(maxWidth: .infinity, alignment: .top)
            }
            .background(Theme.canvas)
        }
        .sheet(isPresented: $state.showsOnboarding) {
            OnboardingView()
                .environmentObject(state)
                .environmentObject(state.battery)
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch state.section {
        case .scan: SmartScanView()
        case .cleanup: CleanupView()
        case .diskMap: DiskMapView()
        case .uninstaller: UninstallerView()
        case .monitor: MonitorView()
        case .startup: StartupView()
        case .maintenance: MaintenanceView()
        case .security: SecurityView()
        case .battery: BatteryPage()
        case .history: HistoryView()
        }
    }
}

private struct Sidebar: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 10) {
                IconTile(systemName: "heart.fill", size: 34)
                Text("Brizza Care")
                    .font(.system(size: 17, weight: .heavy))
                    .foregroundStyle(Theme.inkFixed)
            }
            .padding(.horizontal, 8)
            .padding(.top, 8)
            .padding(.bottom, 18)

            ForEach(state.sections.filter { $0 != .history }) { section in
                SidebarButton(section: section)
            }

            Spacer(minLength: 12)

            SidebarButton(section: .history)

            Text(state.macDescription)
                .font(.system(size: 11))
                .foregroundStyle(Theme.inkFixed)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.4), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .padding(.top, 8)
        }
        .padding(12)
        .frame(width: 236)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Theme.aqua)
    }
}

private struct SidebarButton: View {
    @EnvironmentObject private var state: AppState
    let section: AppState.Section

    var body: some View {
        let isSelected = state.section == section
        Button {
            state.section = section
        } label: {
            HStack(spacing: 10) {
                Image(systemName: section.symbol)
                    .font(.system(size: 14, weight: .semibold))
                    .frame(width: 20)
                    .foregroundStyle(isSelected ? Theme.aqua : Theme.inkFixed)
                Text(section.title)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? Color.white : Theme.inkFixed)
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .contentShape(Rectangle())
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(isSelected ? Theme.inkFixed : Color.clear)
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Aparece quando o app foi atualizado e o serviço instalado ficou para trás.
private struct HelperUpdateBanner: View {
    @EnvironmentObject private var state: AppState
    @EnvironmentObject private var battery: BatteryModel

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "arrow.triangle.2.circlepath").font(.system(size: 18, weight: .bold))
            VStack(alignment: .leading, spacing: 2) {
                Text(state.helperNotResponding ? "O serviço do Brizza Care não respondeu" : "Atualize o serviço do Brizza Care")
                    .font(.system(size: 14, weight: .bold))
                Text(state.helperNotResponding
                     ? "Reative para voltar a limpar pastas do sistema e proteger a bateria. O macOS vai pedir sua senha."
                     : "O app foi atualizado. O macOS vai pedir sua senha uma vez.")
                    .font(.system(size: 12))
            }
            Spacer()
            Button(battery.isWorking ? "Atualizando…" : (state.helperNotResponding ? "Reativar" : "Atualizar")) { state.updateHelper() }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(battery.isWorking)
        }
        .padding(14)
        .background(Theme.sunTint, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
