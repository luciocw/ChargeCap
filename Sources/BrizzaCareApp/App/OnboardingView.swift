import SwiftUI

/// Boas-vindas em três passos. Dá para pular: tudo pode ser feito depois.
struct OnboardingView: View {
    @EnvironmentObject private var state: AppState
    @EnvironmentObject private var battery: BatteryModel
    @State private var step = 0
    @State private var hasDiskAccess = SystemInfo.hasFullDiskAccess

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 6) {
                ForEach(0..<3) { index in
                    Capsule()
                        .fill(index <= step ? Theme.aqua : Theme.surfaceBorder)
                        .frame(width: index == step ? 28 : 10, height: 6)
                }
            }
            .animation(.spring(response: 0.4), value: step)

            Group {
                switch step {
                case 0: welcome
                case 1: diskAccess
                default: service
                }
            }
            .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))

            Spacer(minLength: 0)

            HStack {
                Button("Agora não") { state.finishOnboarding() }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.secondaryText)
                Spacer()
                Button(step == 2 ? "Começar" : "Continuar") {
                    if step == 2 {
                        state.finishOnboarding()
                    } else {
                        withAnimation { step += 1 }
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(32)
        .frame(width: 520, height: 440)
        .background(Theme.canvas)
        .onReceive(Timer.publish(every: 2, on: .main, in: .common).autoconnect()) { _ in
            hasDiskAccess = SystemInfo.hasFullDiskAccess
        }
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 14) {
            IconTile(systemName: "heart.fill", size: 56)
            Text("Boas-vindas ao Brizza Care")
                .font(.system(size: 26, weight: .heavy))
            Text("Ele mantém seu Mac limpo, rápido e com a bateria saudável. Na maior parte do tempo, basta tocar em Escanear e depois em Resolver.")
                .font(.system(size: 14))
                .foregroundStyle(Theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            Label("Nada é apagado sem você ver antes.", systemImage: "eye")
            Label("Quase tudo vai para a Lixeira e pode voltar.", systemImage: "arrow.uturn.backward")
        }
        .font(.system(size: 13, weight: .medium))
    }

    private var diskAccess: some View {
        VStack(alignment: .leading, spacing: 14) {
            IconTile(systemName: "lock.open", color: Theme.sun, size: 56)
            Text("Deixe o Brizza Care ver o disco inteiro")
                .font(.system(size: 24, weight: .heavy))
            Text("Sem o Acesso Total ao Disco, o macOS esconde algumas pastas (como anexos do Mail) e a limpeza fica pela metade.")
                .font(.system(size: 14))
                .foregroundStyle(Theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            if hasDiskAccess {
                Label("Acesso liberado. Tudo certo!", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(Theme.good)
                    .font(.system(size: 14, weight: .semibold))
            } else {
                Text("Em Ajustes, ligue a chave ao lado de Brizza Care. Se ele não estiver na lista, toque em + e escolha o Brizza Care em Aplicativos.")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Abrir Ajustes") { SystemInfo.openFullDiskAccessSettings() }
                    .buttonStyle(SecondaryButtonStyle())
            }
        }
    }

    private var service: some View {
        VStack(alignment: .leading, spacing: 14) {
            IconTile(systemName: "key.fill", color: Theme.coral, size: 56)
            Text("Ative o serviço do Brizza Care")
                .font(.system(size: 24, weight: .heavy))
            Text(state.hasBattery
                 ? "Ele protege a bateria e faz as limpezas que mexem em pastas do sistema. O macOS pede sua senha uma única vez."
                 : "Ele faz as limpezas e a manutenção que mexem em pastas do sistema. O macOS pede sua senha uma única vez.")
                .font(.system(size: 14))
                .foregroundStyle(Theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            if battery.serviceState == .running || battery.serviceState == .starting || HelperClient.isInstalled {
                Label("Serviço ativo.", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(Theme.good)
                    .font(.system(size: 14, weight: .semibold))
            } else {
                Button(battery.isWorking ? "Ativando…" : "Ativar agora") { battery.installService() }
                    .buttonStyle(SecondaryButtonStyle())
                    .disabled(battery.isWorking)
            }
            if let message = battery.errorMessage {
                Text(message).font(.footnote).foregroundStyle(Theme.warning)
            }
        }
    }
}
