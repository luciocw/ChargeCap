import AppKit
import BrizzaCore
import SwiftUI

struct UninstallerView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        UninstallerContent(model: state.uninstaller)
    }
}

private struct UninstallerContent: View {
    @ObservedObject var model: UninstallerModel
    @State private var showsOrphans = false
    @State private var confirming = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            PageHeader(
                title: "Desinstalador",
                subtitle: "Remove o app e tudo o que ele deixou espalhado. Vai para a Lixeira e pode voltar."
            )
            if let message = model.message {
                Text(message)
                    .font(.system(size: 13, weight: .medium))
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.aquaTint, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            HStack(alignment: .top, spacing: 16) {
                appList
                    .frame(width: 320)
                detail
            }
            orphansCard
        }
        .task {
            if model.apps.isEmpty { await model.load() }
        }
        .confirmationDialog(
            "Desinstalar \(model.selectedApp?.name ?? "")?",
            isPresented: $confirming
        ) {
            Button("Mover para a Lixeira") { Task { await model.uninstallSelected() } }
            Button("Apagar de vez", role: .destructive) { Task { await model.uninstallSelected(permanently: true) } }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("\(Formatting.bytes(model.totalToRemove)) entre o app e as sobras marcadas.\n\nMover para a Lixeira: dá para desfazer pelo Histórico.\nApagar de vez: libera o espaço na hora, sem volta.")
        }
    }

    private var appList: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField("Buscar app", text: $model.searchText)
                .textFieldStyle(.roundedBorder)
            if model.isLoading {
                ProgressCard(text: "Listando apps…")
            } else {
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(model.filteredApps) { app in
                            Button {
                                Task { await model.select(app) }
                            } label: {
                                HStack(spacing: 10) {
                                    Image(nsImage: NSWorkspace.shared.icon(forFile: app.url.path))
                                        .resizable()
                                        .frame(width: 28, height: 28)
                                    Text(app.name).font(.system(size: 13, weight: .medium)).lineLimit(1)
                                    Spacer()
                                    Text(app.size > 0 ? Formatting.bytes(app.size) : "…")
                                        .font(.system(size: 11))
                                        .foregroundStyle(Theme.secondaryText)
                                        .monospacedDigit()
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .contentShape(Rectangle())
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(model.selectedApp == app ? Theme.aquaTint : Color.clear)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .frame(height: 420)
            }
        }
        .padding(12)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    @ViewBuilder
    private var detail: some View {
        if let app = model.selectedApp {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 14) {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: app.url.path))
                        .resizable()
                        .frame(width: 56, height: 56)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(app.name).font(.system(size: 20, weight: .heavy))
                        Text("Total: \(Formatting.bytes(model.totalToRemove))")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.secondaryText)
                    }
                }
                if model.isRunning(app) {
                    HStack {
                        Text("O app está aberto. Feche antes de desinstalar.")
                            .font(.system(size: 13))
                        Spacer()
                        Button("Fechar o app") { model.quit(app) }
                            .buttonStyle(SecondaryButtonStyle())
                    }
                    .padding(12)
                    .background(Theme.sunTint, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                if model.isFindingLeftovers {
                    ProgressCard(text: "Procurando as sobras…")
                } else {
                    Text(model.leftovers.isEmpty ? "Nenhuma sobra encontrada." : "Sobras encontradas")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Theme.secondaryText)
                    ForEach(model.leftovers) { leftover in
                        HStack {
                            Toggle("", isOn: Binding(
                                get: { !model.excludedLeftovers.contains(leftover.url) },
                                set: { keep in
                                    if keep { model.excludedLeftovers.remove(leftover.url) } else { model.excludedLeftovers.insert(leftover.url) }
                                }
                            ))
                            .toggleStyle(.checkbox)
                            .labelsHidden()
                            Text(LeftoverLabel.text(for: leftover.url))
                                .font(.system(size: 13))
                            Spacer()
                            Text(Formatting.bytes(leftover.size)).font(.system(size: 12)).monospacedDigit()
                        }
                    }
                    DetailsDisclosure {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(app.url.path)
                            ForEach(model.leftovers) { Text($0.url.path) }
                        }
                        .font(.system(size: 11, design: .monospaced))
                        .textSelection(.enabled)
                    }
                }
                Spacer(minLength: 0)
                Button(model.isRemoving ? "Desinstalando…" : "Desinstalar \(app.name)") { confirming = true }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(model.isRemoving || model.isFindingLeftovers || model.isRunning(app))
            }
            .padding(20)
            .frame(maxWidth: .infinity, minHeight: 470, alignment: .topLeading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        } else {
            Card(tint: Theme.aquaTint) {
                Text("Escolha um app na lista").font(.system(size: 15, weight: .bold))
                Text("Os apps da Apple ficam de fora porque fazem parte do macOS.")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.secondaryText)
            }
        }
    }

    private var orphansCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Sobras de apps que você já apagou").font(.system(size: 15, weight: .bold))
                    Text("Arquivos de apps que foram para a Lixeira sem desinstalador.")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.secondaryText)
                }
                Spacer()
                Button("Procurar") {
                    showsOrphans = true
                    Task { await model.findOrphans() }
                }
                .buttonStyle(SecondaryButtonStyle())
            }
            if showsOrphans {
                if model.orphans.isEmpty {
                    Text("Nada encontrado.").font(.system(size: 13)).foregroundStyle(Theme.secondaryText)
                } else {
                    ForEach(model.orphans) { orphan in
                        HStack {
                            Text(orphan.url.lastPathComponent).font(.system(size: 13))
                            Spacer()
                            Text(Formatting.bytes(orphan.size)).font(.system(size: 12)).monospacedDigit()
                        }
                    }
                    Button("Mover todas para a Lixeira") { Task { await model.removeOrphans(model.orphans) } }
                        .buttonStyle(PrimaryButtonStyle())
                }
            }
        }
        .padding(18)
        .background(Theme.sunTint, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

/// Descrição amigável de uma sobra: "Preferências", "Arquivos temporários"…
enum LeftoverLabel {
    static func text(for url: URL) -> String {
        let folder = url.deletingLastPathComponent().lastPathComponent
        let kind: String
        switch folder {
        case "Application Support": kind = "Dados do app"
        case "Caches": kind = "Arquivos temporários"
        case "Preferences": kind = "Preferências"
        case "Containers", "Group Containers": kind = "Dados do app"
        case "Saved Application State": kind = "Janelas salvas"
        case "Logs": kind = "Registros"
        case "LaunchAgents", "LaunchDaemons": kind = "Abre sozinho"
        case "PrivilegedHelperTools": kind = "Ajudante do sistema"
        default: kind = folder
        }
        let isSystem = !url.path.hasPrefix(FileManager.default.homeDirectoryForCurrentUser.path + "/")
        return isSystem ? "\(kind) (todos os usuários)" : kind
    }
}
