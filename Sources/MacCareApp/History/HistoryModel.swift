import Foundation
import MacCareCore

/// Tudo o que o app fez, com desfazer quando possível.
@MainActor
final class HistoryModel: ObservableObject {
    @Published private(set) var entries: [HistoryEntry] = []
    @Published private(set) var restoringID: UUID?
    @Published var message: String?

    private let store = HistoryStore()

    init() {
        entries = store.load()
    }

    func record(kind: HistoryEntry.Kind, title: String, items: [HistoryItem]) {
        let entry = HistoryEntry(date: Date(), kind: kind, title: title, items: items)
        do {
            entries = try store.append(entry)
        } catch {
            entries.insert(entry, at: 0)
        }
    }

    var totalFreed: Int64 {
        entries.filter { $0.kind == .cleanup || $0.kind == .uninstall }.reduce(0) { $0 + $1.bytesFreed }
    }

    func undo(_ entry: HistoryEntry) async {
        guard entry.canUndo else { return }
        restoringID = entry.id
        let restored = await CleanupExecutor.restore(entry)
        if restored > 0 {
            entries = (try? store.markRestored(entry.id, at: Date())) ?? entries
            message = restored == 1 ? "1 item voltou ao lugar." : "\(restored) itens voltaram ao lugar."
        } else {
            message = "Não foi possível desfazer. Os itens podem já ter saído da Lixeira."
        }
        restoringID = nil
    }
}
