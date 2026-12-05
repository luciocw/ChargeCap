import SwiftUI

/// Janela da primeira abertura: mostra onde fica o ícone e já permite ativar a proteção.
struct WelcomeView: View {
    @EnvironmentObject private var model: AppModel
    let onClose: () -> Void

    init(onClose: @escaping () -> Void) {
        self.onClose = onClose
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 56, height: 56)
                VStack(alignment: .leading, spacing: 2) {
                    Text("O ChargeCap fica na barra de menus")
                        .font(.title3.weight(.semibold))
                    Text("Ele não aparece no Dock.")
                        .foregroundStyle(.secondary)
                }
            }

            MenuBarPreview()

            Text("Procure o ícone de bateria no alto da tela, à direita, perto do relógio. É por ali que você escolhe o limite e vê a saúde da bateria.")
                .fixedSize(horizontal: false, vertical: true)

            Divider()

            protectionStep

            HStack {
                Spacer()
                Button("Entendi", action: onClose)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 420)
    }

    @ViewBuilder
    private var protectionStep: some View {
        switch model.serviceState {
        case .notInstalled:
            VStack(alignment: .leading, spacing: 8) {
                Text("Para começar, ative a proteção. O macOS vai pedir sua senha uma única vez.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button(model.isWorking ? "Ativando…" : "Ativar proteção agora") { model.installService() }
                    .disabled(model.isWorking)
                if let message = model.errorMessage {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
            }
        case .starting, .running:
            Label("Proteção ativa. A bateria vai parar em \(model.settings.chargeLimit)%.", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
        case .notResponding:
            Label("A proteção está instalada, mas não respondeu ainda.", systemImage: "exclamationmark.triangle")
                .foregroundStyle(.orange)
        }
    }
}

/// Desenho simples de uma barra de menus com o ícone do ChargeCap em destaque.
private struct MenuBarPreview: View {
    var body: some View {
        HStack(spacing: 14) {
            Spacer()
            Image(systemName: "wifi")
            HStack(spacing: 4) {
                Image(nsImage: MenuBarIcon.image(percent: 72, limit: 80))
                Text("72%")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(RoundedRectangle(cornerRadius: 5).strokeBorder(Color.accentColor, lineWidth: 2))
            Text("Sáb 18:40")
        }
        .font(.system(size: 13))
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.06)))
    }
}
