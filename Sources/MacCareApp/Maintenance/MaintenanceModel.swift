import Foundation
import MacCareCore

@MainActor
final class MaintenanceModel: ObservableObject {
    enum TaskState: Equatable {
        case idle
        case running
        case finished(succeeded: Bool, message: String)
    }

    @Published private(set) var states: [MaintenanceTask: TaskState] = [:]

    let history: HistoryModel

    init(history: HistoryModel) {
        self.history = history
    }

    func state(of task: MaintenanceTask) -> TaskState {
        states[task] ?? .idle
    }

    var isAnyRunning: Bool { states.values.contains(.running) }

    func run(_ task: MaintenanceTask) async {
        guard state(of: task) != .running else { return }
        states[task] = .running
        let succeeded: Bool
        if task.needsPrivileges {
            succeeded = (try? await HelperClient.runMaintenance(task))?.succeeded ?? false
        } else {
            var ok = true
            for command in task.commands {
                let output = await Shell.run(command, timeout: 900)
                if !output.succeeded { ok = false; break }
            }
            succeeded = ok
        }
        let message = task.resultMessage(succeeded: succeeded)
        states[task] = .finished(succeeded: succeeded, message: message)
        if succeeded {
            history.record(kind: .maintenance, title: task.title, items: [])
        }
    }

    /// Rotinas rápidas e sem efeito colateral, para o botão "Rodar as recomendadas".
    static let recommended: [MaintenanceTask] = [.flushDNS, .resetQuickLook, .thinTimeMachineSnapshots]

    func runRecommended() async {
        for task in Self.recommended {
            await run(task)
        }
    }
}
