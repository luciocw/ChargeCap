import MacCareCore
import SwiftUI

struct StartupView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        StartupContent(model: state.startup)
    }
}

private struct StartupContent: View {
    @ObservedObject var model: StartupModel

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            PageHeader(
                title: "Inicialização",
                subtitle: "O que abre sozinho quando o Mac liga. Menos itens, Mac mais rápido. Desligar não apaga nada."
            )
            if let message = model.message {
                Text(message).font(.system(size: 13)).foregroundStyle(Theme.warning)
            }
            if model.isLoading && model.items.isEmpty {
                ProgressCard(text: "Procurando…")
            } else if model.visibleItems.isEmpty {
                Card(tint: Theme.aquaTint) {
                    Text("Nenhum item extra abrindo sozinho.").font(.system(size: 15, weight: .bold))
                }
            } else {
                VStack(spacing: 0) {
                    ForEach(model.visibleItems) { item in
                        HStack(spacing: 12) {
                            IconTile(systemName: item.scope == .systemDaemon ? "gearshape.2" : "person.crop.circle", size: 30)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.displayName).font(.system(size: 14, weight: .semibold))
                                Text(item.scope.title).font(.system(size: 12)).foregroundStyle(Theme.secondaryText)
                            }
                            Spacer()
                            if model.busyItem == item.url {
                                ProgressView().controlSize(.small)
                            }
                            Toggle("", isOn: Binding(
                                get: { item.isEnabled },
                                set: { value in Task { await model.setEnabled(item, value) } }
                            ))
                            .toggleStyle(.switch)
                            .labelsHidden()
                            .accessibilityLabel("Abrir \(item.displayName) sozinho")
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        Divider().opacity(0.4)
                    }
                }
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                DetailsDisclosure {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(model.visibleItems) { item in
                            Text("\(item.label) — \(item.program ?? "?")")
                        }
                    }
                    .font(.system(size: 11, design: .monospaced))
                    .textSelection(.enabled)
                }
            }
            Card(tint: Theme.skyTint) {
                Text("Apps que abrem ao entrar na conta").font(.system(size: 15, weight: .bold))
                Text("Os apps que você escolheu para abrir no login ficam nos Ajustes do Sistema.")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.secondaryText)
                Button("Abrir Itens de Início") { model.openLoginItemsSettings() }
                    .buttonStyle(SecondaryButtonStyle())
            }
        }
        .task { await model.load() }
    }
}
