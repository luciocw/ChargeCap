import AppKit
import Foundation
import BrizzaCore

/// Lista os apps, acha as sobras de cada um e remove tudo junto.
@MainActor
final class UninstallerModel: ObservableObject {
    struct Leftover: Identifiable, Hashable {
        var id: URL { url }
        let url: URL
        let size: Int64
        var isSystem: Bool { !url.path.hasPrefix(FileManager.default.homeDirectoryForCurrentUser.path + "/") }
    }

    @Published private(set) var apps: [InstalledApp] = []
    @Published private(set) var isLoading = false
    @Published var selectedApp: InstalledApp?
    @Published private(set) var leftovers: [Leftover] = []
    @Published private(set) var isFindingLeftovers = false
    @Published var excludedLeftovers: Set<URL> = []
    @Published private(set) var orphans: [Leftover] = []
    @Published private(set) var isRemoving = false
    @Published var message: String?
    @Published var searchText = ""

    let history: HistoryModel

    init(history: HistoryModel) {
        self.history = history
    }

    var filteredApps: [InstalledApp] {
        let visible = apps.filter { !$0.isAppleApp }
        guard !searchText.isEmpty else { return visible }
        return visible.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
    }

    /// Lista os apps na hora e mede o tamanho de cada um em seguida (apps grandes demoram).
    func load() async {
        guard !isLoading else { return }
        isLoading = true
        let listed = await Task.detached(priority: .userInitiated) { Self.findApps() }.value
        apps = listed
        isLoading = false
        let sized = await Task.detached(priority: .utility) {
            listed.map { app in
                InstalledApp(
                    url: app.url,
                    name: app.name,
                    bundleIdentifier: app.bundleIdentifier,
                    size: LocalFileSystem.directorySize(app.url),
                    isAppleApp: app.isAppleApp
                )
            }
        }.value
        let removed = Set(listed.map(\.url)).subtracting(apps.map(\.url))
        apps = sized.filter { !removed.contains($0.url) }
        if let selected = selectedApp, let updated = apps.first(where: { $0.url == selected.url }) {
            selectedApp = updated
        }
    }

    func select(_ app: InstalledApp) async {
        selectedApp = app
        leftovers = []
        excludedLeftovers = []
        isFindingLeftovers = true
        leftovers = await Task.detached(priority: .userInitiated) { Self.findLeftovers(for: app) }.value
        isFindingLeftovers = false
    }

    var totalToRemove: Int64 {
        guard let app = selectedApp else { return 0 }
        return app.size + leftovers.filter { !excludedLeftovers.contains($0.url) }.reduce(0) { $0 + $1.size }
    }

    func isRunning(_ app: InstalledApp) -> Bool {
        guard let bundleID = app.bundleIdentifier else { return false }
        return !NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty
    }

    func quit(_ app: InstalledApp) {
        guard let bundleID = app.bundleIdentifier else { return }
        NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).forEach { $0.terminate() }
    }

    /// - Parameter permanently: apaga de vez, sem passar pela Lixeira (não dá para desfazer).
    func uninstallSelected(permanently: Bool = false) async {
        guard let app = selectedApp else { return }
        if isRunning(app) {
            message = "Feche o \(app.name) antes de desinstalar."
            return
        }
        isRemoving = true
        let removal: RemovalMethod = permanently ? .delete : .trash
        var requests = [CleanupExecutor.Request(url: app.url, size: app.size, removal: removal)]
        requests += leftovers.filter { !excludedLeftovers.contains($0.url) }.map {
            CleanupExecutor.Request(url: $0.url, size: $0.size, removal: removal)
        }
        let outcome = await CleanupExecutor.remove(requests)
        if !outcome.historyItems.isEmpty {
            history.record(
                kind: .uninstall,
                title: permanently ? "\(app.name) apagado de vez" : "\(app.name) desinstalado",
                items: outcome.historyItems
            )
        }
        if outcome.failed.contains(app.url) {
            message = "Não foi possível remover o \(app.name). Verifique se o serviço do Brizza Care está ativo."
        } else {
            message = permanently
                ? "\(app.name) foi apagado de vez. \(Formatting.bytes(outcome.freed)) liberados."
                : "\(app.name) foi para a Lixeira com \(Formatting.bytes(outcome.freed)) de arquivos."
            apps.removeAll { $0.url == app.url }
            selectedApp = nil
            leftovers = []
        }
        isRemoving = false
    }

    // MARK: - Sobras de apps já apagados

    func findOrphans() async {
        let installed = Set(apps.compactMap(\.bundleIdentifier))
        orphans = await Task.detached(priority: .utility) { Self.findOrphans(installedBundleIDs: installed) }.value
    }

    func removeOrphans(_ selected: [Leftover]) async {
        let outcome = await CleanupExecutor.remove(selected.map {
            CleanupExecutor.Request(url: $0.url, size: $0.size, removal: .trash)
        })
        if !outcome.historyItems.isEmpty {
            history.record(kind: .uninstall, title: "Sobras de apps removidos: \(Formatting.bytes(outcome.freed))", items: outcome.historyItems)
        }
        let removed = Set(outcome.historyItems.map { URL(fileURLWithPath: $0.originalPath) })
        orphans.removeAll { removed.contains($0.url) }
        message = "\(Formatting.bytes(outcome.freed)) de sobras foram para a Lixeira."
    }

    // MARK: - Leitura do disco (fora da thread principal)

    nonisolated static func findApps() -> [InstalledApp] {
        let manager = FileManager.default
        let folders = [
            URL(fileURLWithPath: "/Applications"),
            manager.homeDirectoryForCurrentUser.appendingPathComponent("Applications")
        ]
        var result: [InstalledApp] = []
        for folder in folders {
            guard let items = try? manager.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) else { continue }
            for url in items {
                if url.pathExtension == "app" {
                    if let app = appInfo(url) { result.append(app) }
                } else if (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true,
                          let inner = try? manager.contentsOfDirectory(at: url, includingPropertiesForKeys: nil) {
                    // Apps dentro de pastas (ex.: /Applications/Adobe Photoshop/Photoshop.app).
                    for innerURL in inner where innerURL.pathExtension == "app" {
                        if let app = appInfo(innerURL) { result.append(app) }
                    }
                }
            }
        }
        return result.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    nonisolated static func appInfo(_ url: URL) -> InstalledApp? {
        let bundle = Bundle(url: url)
        let bundleID = bundle?.bundleIdentifier
        let name = (bundle?.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
            ?? (bundle?.object(forInfoDictionaryKey: "CFBundleName") as? String)
            ?? url.deletingPathExtension().lastPathComponent
        let isApple = bundleID?.hasPrefix("com.apple.") ?? false
        if bundleID == AppIdentity.bundleIdentifier { return nil }
        return InstalledApp(
            url: url,
            name: name,
            bundleIdentifier: bundleID,
            size: 0,
            isAppleApp: isApple
        )
    }

    nonisolated static func libraryFolders() -> [URL] {
        let library = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library")
        return LeftoverMatcher.userLibraryFolders.map { library.appendingPathComponent($0) }
            + LeftoverMatcher.systemLibraryFolders.map { URL(fileURLWithPath: $0) }
    }

    nonisolated static func findLeftovers(for app: InstalledApp) -> [Leftover] {
        let fileSystem = LocalFileSystem()
        let home = FileManager.default.homeDirectoryForCurrentUser.path + "/"
        var result: [Leftover] = []
        for folder in libraryFolders() {
            for entry in fileSystem.children(of: folder) where LeftoverMatcher.matches(itemName: entry.name, app: app) {
                let isUserItem = entry.url.path.hasPrefix(home)
                if isUserItem || PrivilegedPathPolicy.validate(entry.url.path) == .allowed {
                    result.append(Leftover(url: entry.url, size: entry.size))
                }
            }
        }
        return result.sorted { $0.size > $1.size }
    }

    nonisolated static func findOrphans(installedBundleIDs: Set<String>) -> [Leftover] {
        let library = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library")
        // Só pastas onde o nome é o bundle ID: o risco de falso positivo é baixo.
        let folders = ["Containers", "Saved Application State", "Caches", "Application Support", "HTTPStorages"]
        let fileSystem = LocalFileSystem()
        var result: [Leftover] = []
        for folder in folders {
            for entry in fileSystem.children(of: library.appendingPathComponent(folder))
            where LeftoverMatcher.isOrphan(itemName: entry.name, installedBundleIDs: installedBundleIDs) {
                // Confere com o macOS se o app existe em algum outro lugar do disco.
                let bundleID = entry.name.replacingOccurrences(of: ".savedState", with: "")
                if NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) != nil { continue }
                result.append(Leftover(url: entry.url, size: entry.size))
            }
        }
        return result.sorted { $0.size > $1.size }
    }
}
