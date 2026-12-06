import AppKit
import MacCareCore
import SwiftUI

struct DiskMapView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        DiskMapContent(model: state.diskMap)
    }
}

private struct DiskMapContent: View {
    @ObservedObject var model: DiskMapModel
    private let colors = [Theme.inkFixed, Color(hex: 0x1FA38F), Theme.sun, Theme.coral, Color(hex: 0x8FB8FF)]

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            PageHeader(
                title: "Mapa do disco",
                subtitle: "O que ocupa espaço na sua pasta pessoal. Toque numa pasta para ver o que tem dentro."
            )
            HStack {
                Button {
                    Task { await model.goUp() }
                } label: {
                    Label("Voltar", systemImage: "chevron.left")
                }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(model.current.standardizedFileURL.path == model.home.standardizedFileURL.path)
                Text(model.current.path.replacingOccurrences(of: model.home.path, with: "~"))
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer()
                Text(Formatting.bytes(model.total)).font(.system(size: 15, weight: .bold))
            }
            if model.isLoading {
                ProgressCard(text: "Medindo as pastas…")
            } else {
                // Faixa proporcional no topo.
                GeometryReader { proxy in
                    HStack(spacing: 2) {
                        ForEach(Array(model.folders.prefix(5).enumerated()), id: \.element.url) { index, folder in
                            Rectangle()
                                .fill(colors[index % colors.count])
                                .frame(width: max(2, proxy.size.width * CGFloat(folder.size) / CGFloat(max(model.total, 1))))
                        }
                        Rectangle().fill(Theme.surfaceBorder)
                    }
                }
                .frame(height: 16)
                .clipShape(Capsule())

                VStack(spacing: 0) {
                    ForEach(Array(model.folders.prefix(40).enumerated()), id: \.element.url) { index, folder in
                        Button {
                            guard isFolder(folder.url) else { NSWorkspace.shared.activateFileViewerSelecting([folder.url]); return }
                            Task { await model.open(folder.url) }
                        } label: {
                            HStack(spacing: 12) {
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(index < 5 ? colors[index % colors.count] : Theme.surfaceBorder)
                                    .frame(width: 10, height: 10)
                                Image(nsImage: NSWorkspace.shared.icon(forFile: folder.url.path))
                                    .resizable()
                                    .frame(width: 20, height: 20)
                                Text(folder.name).font(.system(size: 13, weight: .medium)).lineLimit(1)
                                Spacer()
                                Text(Formatting.bytes(folder.size)).font(.system(size: 13, weight: .semibold)).monospacedDigit()
                                Image(systemName: isFolder(folder.url) ? "chevron.right" : "magnifyingglass")
                                    .font(.system(size: 11))
                                    .foregroundStyle(Theme.secondaryText)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
        .task {
            if model.folders.isEmpty { await model.open(model.home) }
        }
    }

    private func isFolder(_ url: URL) -> Bool {
        let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
        return values?.isDirectory == true && values?.isPackage != true
    }
}
