import Foundation
import BrizzaCore

/// Itens que abrem sozinhos. Desligar não apaga nada: o arquivo é guardado e pode voltar.
@MainActor
final class StartupModel: ObservableObject {
    @Published private(set) var items: [LaunchItem] = []
    @Published private(set) var isLoading = false
    @Published private(set) var busyItem: URL?
    @Published var message: String?

    let history: HistoryModel
    private let paths = UserPaths()

    init(history: HistoryModel) {
        self.history = history
    }

    /// Itens da Apple ficam de fora: são do próprio macOS.
    var visibleItems: [LaunchItem] { items.filter { !$0.isApple } }

    func load() async {
        isLoading = true
        let paths = paths
        items = await Task.detached(priority: .userInitiated) { Self.scan(paths: paths) }.value
        isLoading = false
    }

    func setEnabled(_ item: LaunchItem, _ enabled: Bool) async {
        busyItem = item.url
        defer { busyItem = nil }
        do {
            if item.scope == .user {
                try await setUserItem(item, enabled: enabled)
            } else {
                _ = try await HelperClient.setLaunchItem(item.url.path, enabled: enabled)
            }
            history.record(
                kind: .startup,
                title: enabled ? "\(item.displayName) volta a abrir sozinho" : "\(item.displayName) não abre mais sozinho",
                items: []
            )
            await load()
        } catch {
            message = "Não foi possível mudar \(item.displayName): \(error.localizedDescription)"
        }
    }

    private func setUserItem(_ item: LaunchItem, enabled: Bool) async throws {
        let manager = FileManager.default
        let uid = getuid()
        let agents = paths.library.appendingPathComponent("LaunchAgents")
        if enabled {
            let destination = agents.appendingPathComponent(item.url.lastPathComponent)
            try manager.createDirectory(at: agents, withIntermediateDirectories: true)
            try manager.moveItem(at: item.url, to: destination)
            _ = await Shell.run(["/bin/launchctl", "bootstrap", "gui/\(uid)", destination.path])
        } else {
            _ = await Shell.run(["/bin/launchctl", "bootout", "gui/\(uid)", item.url.path])
            try manager.createDirectory(at: paths.disabledLaunchAgents, withIntermediateDirectories: true)
            let destination = paths.disabledLaunchAgents.appendingPathComponent(item.url.lastPathComponent)
            if manager.fileExists(atPath: destination.path) { try manager.removeItem(at: destination) }
            try manager.moveItem(at: item.url, to: destination)
        }
    }

    func openLoginItemsSettings() {
        SystemInfo.open("x-apple.systempreferences:com.apple.LoginItems-Settings.extension")
    }

    nonisolated static func scan(paths: UserPaths) -> [LaunchItem] {
        var result: [LaunchItem] = []
        let sources: [(URL, LaunchItem.Scope, Bool)] = [
            (paths.library.appendingPathComponent("LaunchAgents"), .user, true),
            (paths.disabledLaunchAgents, .user, false),
            (URL(fileURLWithPath: "/Library/LaunchAgents"), .systemAgent, true),
            (URL(fileURLWithPath: "/Library/LaunchDaemons"), .systemDaemon, true)
        ]
        for (folder, scope, enabled) in sources {
            result += items(in: folder, scope: scope, enabled: enabled)
        }
        // Itens do sistema desligados pelo Brizza Care ficam guardados com a pasta no nome.
        let disabled = AppIdentity.disabledSystemLaunchItems
        if let names = try? FileManager.default.contentsOfDirectory(atPath: disabled.path) {
            for name in names {
                guard let original = DisabledLaunchItemName.originalPath(forStoredName: name) else { continue }
                let url = disabled.appendingPathComponent(name)
                let scope: LaunchItem.Scope = original.contains("/LaunchDaemons/") ? .systemDaemon : .systemAgent
                if let data = try? Data(contentsOf: url),
                   let item = LaunchItem.parse(data: data, url: url, scope: scope, isEnabled: false) {
                    result.append(item)
                }
            }
        }
        return result.sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
    }

    nonisolated static func items(in folder: URL, scope: LaunchItem.Scope, enabled: Bool) -> [LaunchItem] {
        guard let urls = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) else { return [] }
        return urls.filter { $0.pathExtension == "plist" }.compactMap { url in
            guard let data = try? Data(contentsOf: url) else { return nil }
            return LaunchItem.parse(data: data, url: url, scope: scope, isEnabled: enabled)
        }
    }
}
