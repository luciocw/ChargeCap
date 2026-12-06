import Foundation
import MacCareCore

/// Mapa do disco: o que ocupa espaço na pasta pessoal, pasta por pasta.
@MainActor
final class DiskMapModel: ObservableObject {
    @Published private(set) var folders: [FolderUsage] = []
    @Published private(set) var current: URL = FileManager.default.homeDirectoryForCurrentUser
    @Published private(set) var isLoading = false

    var home: URL { FileManager.default.homeDirectoryForCurrentUser }
    var total: Int64 { folders.reduce(0) { $0 + $1.size } }

    func open(_ url: URL) async {
        current = url
        isLoading = true
        folders = await Task.detached(priority: .userInitiated) {
            LocalFileSystem().children(of: url)
                .map { FolderUsage(url: $0.url, size: $0.size) }
                .filter { $0.size > 0 }
                .sorted { $0.size > $1.size }
        }.value
        isLoading = false
    }

    func goUp() async {
        guard current.standardizedFileURL.path != home.standardizedFileURL.path else { return }
        await open(current.deletingLastPathComponent())
    }
}
