import MacCareCore
import SwiftUI

struct MaintenanceView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        MaintenanceContent(model: state.maintenance)
    }
}

private struct MaintenanceContent: View {
    @ObservedObject var model: MaintenanceModel

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .bottom) {
                PageHeader(
                    title: "Manutenção",
                    subtitle: "Pequenos consertos com um toque. Use quando algo estiver estranho."
                )
                Button("Rodar as recomendadas") { Task { await model.runRecommended() } }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(model.isAnyRunning)
            }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)], spacing: 16) {
                ForEach(MaintenanceTask.allCases) { task in
                    TaskCard(model: model, task: task)
                }
            }
        }
    }
}

private struct TaskCard: View {
    @ObservedObject var model: MaintenanceModel
    let task: MaintenanceTask

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                IconTile(systemName: task.symbolName)
                Text(task.title).font(.system(size: 14, weight: .bold)).fixedSize(horizontal: false, vertical: true)
            }
            Text(task.explanation)
                .font(.system(size: 12))
                .foregroundStyle(Theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            HStack {
                switch model.state(of: task) {
                case .idle:
                    EmptyView()
                case .running:
                    ProgressView().controlSize(.small)
                    Text("Rodando…").font(.system(size: 12))
                case let .finished(succeeded, message):
                    Image(systemName: succeeded ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(succeeded ? Theme.good : Theme.warning)
                    Text(message).font(.system(size: 12)).fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Button("Rodar") { Task { await model.run(task) } }
                    .buttonStyle(SecondaryButtonStyle())
                    .disabled(model.state(of: task) == .running)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 170, alignment: .topLeading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.surfaceBorder))
    }
}
