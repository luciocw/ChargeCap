import BrizzaCore
import SwiftUI

struct SecurityView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        SecurityContent(model: state.security)
    }
}

private struct SecurityContent: View {
    @ObservedObject var model: SecurityModel

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .bottom) {
                PageHeader(
                    title: "Segurança",
                    subtitle: "As proteções do macOS e o seu backup. O Brizza Care só confere; quem protege é o próprio macOS."
                )
                Button("Conferir de novo") { Task { await model.refresh() } }
                    .buttonStyle(SecondaryButtonStyle())
                    .disabled(model.isChecking)
            }
            if model.isChecking && model.checks.isEmpty {
                ProgressCard(text: "Conferindo…")
            }
            ForEach(model.checks) { check in
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: symbol(for: check.state))
                        .font(.system(size: 22))
                        .foregroundStyle(color(for: check.state))
                        .frame(width: 28)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(check.title).font(.system(size: 15, weight: .bold))
                        Text(check.detail)
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                    if check.state == .attention, let url = check.settingsURL {
                        Button("Resolver nos Ajustes") { SystemInfo.open(url) }
                            .buttonStyle(SecondaryButtonStyle())
                    }
                }
                .padding(18)
                .background(check.state == .attention ? Theme.sunTint : Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
        .task { if model.checks.isEmpty { await model.refresh() } }
    }

    private func symbol(for state: SecurityCheck.State) -> String {
        switch state {
        case .ok: return "checkmark.shield.fill"
        case .attention: return "exclamationmark.shield.fill"
        case .unknown: return "questionmark.circle"
        }
    }

    private func color(for state: SecurityCheck.State) -> Color {
        switch state {
        case .ok: return Theme.good
        case .attention: return Theme.warning
        case .unknown: return Theme.secondaryText
        }
    }
}
