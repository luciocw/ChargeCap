import BrizzaCore
import SwiftUI

struct HistoryView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        HistoryContent(model: state.history)
    }
}

private struct HistoryContent: View {
    @ObservedObject var model: HistoryModel

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            PageHeader(
                title: "Histórico",
                subtitle: "Tudo o que o Brizza Care fez. O que foi para a Lixeira pode voltar ao lugar."
            )
            if model.totalFreed > 0 {
                Card(tint: Theme.aquaTint) {
                    Text("Espaço liberado até hoje").font(.system(size: 13, weight: .semibold))
                    Text(Formatting.bytes(model.totalFreed)).font(.system(size: 34, weight: .heavy))
                }
            }
            if let message = model.message {
                Text(message).font(.system(size: 13, weight: .medium))
            }
            if model.entries.isEmpty {
                Text("Nada por aqui ainda.").foregroundStyle(Theme.secondaryText)
            }
            VStack(spacing: 0) {
                ForEach(model.entries) { entry in
                    HStack(spacing: 12) {
                        IconTile(systemName: symbol(entry.kind), size: 30)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.title).font(.system(size: 13, weight: .semibold))
                            Text(entry.date.formatted(date: .abbreviated, time: .shortened)
                                 + (entry.restoredAt != nil ? " · desfeito" : ""))
                                .font(.system(size: 11))
                                .foregroundStyle(Theme.secondaryText)
                        }
                        Spacer()
                        if model.restoringID == entry.id {
                            ProgressView().controlSize(.small)
                        } else if entry.canUndo {
                            Button("Desfazer") { Task { await model.undo(entry) } }
                                .buttonStyle(SecondaryButtonStyle())
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    Divider().opacity(0.4)
                }
            }
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    private func symbol(_ kind: HistoryEntry.Kind) -> String {
        switch kind {
        case .cleanup: return "trash"
        case .uninstall: return "shippingbox"
        case .startup: return "power"
        case .maintenance: return "wrench.and.screwdriver"
        case .battery: return "battery.75"
        }
    }
}
