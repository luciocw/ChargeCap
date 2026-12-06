import AppKit
import BrizzaCore
import SwiftUI

struct CleanupView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        CleanupContent(model: state.cleanup)
    }
}

private struct CleanupContent: View {
    @ObservedObject var model: CleanupModel
    @State private var tab = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            PageHeader(
                title: "Limpeza",
                subtitle: "Arquivos que ocupam espaço sem necessidade. Os seguros já vêm marcados; o resto, você decide."
            )
            Picker("", selection: $tab) {
                Text("Limpeza do sistema").tag(0)
                Text("Arquivos grandes e repetidos").tag(1)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(maxWidth: 420)

            if tab == 0 {
                systemCleanup
            } else {
                FilesSection(model: model)
            }
        }
        .task {
            if model.phase == .idle { await model.scan() }
        }
    }

    @ViewBuilder
    private var systemCleanup: some View {
        switch model.phase {
        case .idle, .scanning:
            ProgressCard(text: "Procurando arquivos para limpar…")
        case .cleaning:
            ProgressCard(text: "Limpando…")
        case .ready, .done:
            if case let .done(freed, failed) = model.phase {
                ResultBanner(freed: freed, failed: failed) { Task { await model.scan() } }
            }
            if model.visibleGroups.isEmpty {
                Card(tint: Theme.aquaTint) {
                    Text("Nada para limpar agora.").font(.system(size: 15, weight: .semibold))
                    Text("Seu Mac já está em dia. Volte daqui a alguns dias.").foregroundStyle(Theme.secondaryText)
                }
            } else {
                ForEach(CleanupCategory.allCases, id: \.self) { category in
                    let groups = model.visibleGroups.filter { $0.rule.category == category }
                    if !groups.isEmpty {
                        Text(category.title)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(Theme.secondaryText)
                            .padding(.top, 4)
                        ForEach(groups) { group in
                            GroupRow(model: model, group: group)
                        }
                    }
                }
                actionBar
            }
        }
    }

    private var actionBar: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(Formatting.bytes(model.selectedSize)) selecionados")
                    .font(.system(size: 15, weight: .bold))
                Text("Temporários são apagados; o resto vai para a Lixeira.")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.secondaryText)
            }
            Spacer()
            Button("Escanear de novo") { Task { await model.scan() } }
                .buttonStyle(SecondaryButtonStyle())
            Button("Limpar \(Formatting.bytes(model.selectedSize))") { Task { await model.cleanSelected() } }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(model.selectedSize == 0)
        }
        .padding(18)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.surfaceBorder))
    }
}

private struct GroupRow: View {
    @ObservedObject var model: CleanupModel
    let group: CleanupGroup

    var body: some View {
        let isOn = model.selection.selectedRuleIDs.contains(group.rule.id)
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                Toggle("", isOn: Binding(
                    get: { isOn },
                    set: { model.selection.setRule(group.rule.id, selected: $0) }
                ))
                .toggleStyle(.checkbox)
                .labelsHidden()
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(group.rule.title).font(.system(size: 14, weight: .semibold))
                        if !group.rule.isSafeByDefault {
                            Text("Revise")
                                .font(.system(size: 10, weight: .bold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Theme.sunTint, in: Capsule())
                        }
                    }
                    Text(group.rule.explanation)
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Text(Formatting.bytes(group.totalSize))
                    .font(.system(size: 15, weight: .bold))
                    .monospacedDigit()
            }
            DetailsDisclosure {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(group.items.prefix(100)) { item in
                        HStack {
                            Toggle("", isOn: Binding(
                                get: { model.selection.isSelected(item) },
                                set: { model.selection.setItem(item.url, selected: $0) }
                            ))
                            .toggleStyle(.checkbox)
                            .labelsHidden()
                            .disabled(!isOn)
                            Text(item.url.path.replacingOccurrences(of: FileManager.default.homeDirectoryForCurrentUser.path, with: "~"))
                                .font(.system(size: 11, design: .monospaced))
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Spacer()
                            Text(Formatting.bytes(item.size)).font(.system(size: 11)).monospacedDigit()
                        }
                    }
                    if group.items.count > 100 {
                        Text("e mais \(group.items.count - 100) itens").font(.system(size: 11)).foregroundStyle(Theme.secondaryText)
                    }
                }
            }
            .padding(.leading, 30)
        }
        .padding(16)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.surfaceBorder))
    }
}

private struct FilesSection: View {
    @ObservedObject var model: CleanupModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if model.isSearchingFiles {
                ProgressCard(text: "Procurando arquivos grandes e repetidos na sua pasta pessoal…")
            } else if model.largeFiles.isEmpty && model.duplicateGroups.isEmpty {
                Card(tint: Theme.skyTint) {
                    Text("Encontre o que mais ocupa espaço").font(.system(size: 15, weight: .bold))
                    Text("Procura arquivos acima de 200 MB e cópias repetidas em Documentos, Mesa, Downloads e outras pastas suas. Fotos, Música e a Biblioteca ficam de fora. Nada é marcado sozinho.")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Procurar") { Task { await model.findFiles() } }
                        .buttonStyle(PrimaryButtonStyle())
                }
            } else {
                if !model.largeFiles.isEmpty {
                    Text("Arquivos grandes").font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.secondaryText)
                    VStack(spacing: 0) {
                        ForEach(model.largeFiles.prefix(50), id: \.url) { file in
                            FileRow(model: model, file: file, note: nil)
                        }
                    }
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                if !model.duplicateGroups.isEmpty {
                    HStack {
                        Text("Arquivos repetidos · \(Formatting.bytes(FileFinders.reclaimableSize(model.duplicateGroups))) em cópias")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(Theme.secondaryText)
                        Spacer()
                        Button("Marcar as cópias") { model.selectDuplicateCopies() }
                            .buttonStyle(LinkButtonStyle())
                    }
                    ForEach(Array(model.duplicateGroups.prefix(40).enumerated()), id: \.offset) { _, group in
                        VStack(spacing: 0) {
                            ForEach(Array(group.enumerated()), id: \.element.url) { index, file in
                                FileRow(model: model, file: file, note: index == 0 ? "original" : "cópia")
                            }
                        }
                        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
                HStack {
                    Text("\(Formatting.bytes(model.selectedFilesSize)) selecionados")
                        .font(.system(size: 15, weight: .bold))
                    Spacer()
                    Button("Procurar de novo") { Task { await model.findFiles() } }
                        .buttonStyle(SecondaryButtonStyle())
                    Button("Mover para a Lixeira") { Task { await model.trashSelectedFiles() } }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(model.selectedFiles.isEmpty)
                }
            }
        }
    }
}

private struct FileRow: View {
    @ObservedObject var model: CleanupModel
    let file: FileEntry
    let note: String?

    var body: some View {
        HStack(spacing: 10) {
            Toggle("", isOn: Binding(
                get: { model.selectedFiles.contains(file.url) },
                set: { selected in
                    if selected { model.selectedFiles.insert(file.url) } else { model.selectedFiles.remove(file.url) }
                }
            ))
            .toggleStyle(.checkbox)
            .labelsHidden()
            Image(nsImage: NSWorkspace.shared.icon(forFile: file.url.path))
                .resizable()
                .frame(width: 22, height: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text(file.name).font(.system(size: 13, weight: .medium)).lineLimit(1)
                Text(file.url.deletingLastPathComponent().path.replacingOccurrences(of: FileManager.default.homeDirectoryForCurrentUser.path, with: "~"))
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.secondaryText)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            if let note {
                Text(note)
                    .font(.system(size: 10, weight: .bold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(note == "original" ? Theme.aquaTint : Theme.sunTint, in: Capsule())
            }
            Spacer()
            Text(Formatting.bytes(file.size)).font(.system(size: 13, weight: .semibold)).monospacedDigit()
            Button {
                model.revealInFinder(file.url)
            } label: {
                Image(systemName: "magnifyingglass")
            }
            .buttonStyle(.borderless)
            .help("Mostrar no Finder")
            .accessibilityLabel("Mostrar no Finder")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }
}

struct ProgressCard: View {
    let text: String

    var body: some View {
        HStack(spacing: 14) {
            ProgressView().controlSize(.small)
            Text(text).font(.system(size: 14, weight: .medium))
            Spacer()
        }
        .padding(20)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

struct ResultBanner: View {
    let freed: Int64
    let failed: Int
    var onRescan: () -> Void

    private var detail: String {
        guard failed > 0 else { return "Dá para desfazer pelo Histórico." }
        if !HelperClient.isInstalled {
            return "\(failed) itens ficam em pastas do sistema: ative o serviço do Brizza Care em Ajustes para limpar também."
        }
        return "\(failed) itens não puderam sair (podem estar em uso). Dá para desfazer pelo Histórico."
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill").font(.system(size: 22)).foregroundStyle(Theme.good)
            VStack(alignment: .leading, spacing: 2) {
                Text(freed > 0 ? "\(Formatting.bytes(freed)) liberados" : "Pronto")
                    .font(.system(size: 15, weight: .bold))
                Text(detail)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.secondaryText)
            }
            Spacer()
        }
        .padding(16)
        .background(Theme.aquaTint, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
