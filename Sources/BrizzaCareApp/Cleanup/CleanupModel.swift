import AppKit
import CryptoKit
import Foundation
import BrizzaCore

/// Estado da tela Limpeza: scan pelas regras, seleção, arquivos grandes e repetidos.
@MainActor
final class CleanupModel: ObservableObject {
    enum Phase: Equatable {
        case idle
        case scanning
        case ready
        case cleaning
        case done(freed: Int64, failed: Int)
    }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var groups: [CleanupGroup] = []
    @Published var selection = CleanupSelection()
    @Published private(set) var lastScan: Date?

    @Published private(set) var isSearchingFiles = false
    @Published private(set) var largeFiles: [FileEntry] = []
    @Published private(set) var duplicateGroups: [[FileEntry]] = []
    @Published var selectedFiles: Set<URL> = []

    let history: HistoryModel

    init(history: HistoryModel) {
        self.history = history
    }

    var selectedSize: Int64 { selection.totalSize(in: groups) }
    var totalFound: Int64 { groups.reduce(0) { $0 + $1.totalSize } }
    var visibleGroups: [CleanupGroup] { groups.filter { !$0.items.isEmpty } }

    /// Tamanho que o "Resolver" limparia: só as regras seguras.
    var safeSize: Int64 {
        CleanupSelection.safeDefaults(for: groups).totalSize(in: groups)
    }

    /// Scan em andamento. Quem pedir outro enquanto isso espera este terminar
    /// (ex.: Scan inteligente e tela Limpeza abertos ao mesmo tempo).
    private var scanTask: Task<Void, Never>?

    func scan() async {
        if let scanTask {
            await scanTask.value
            return
        }
        guard phase != .cleaning else { return }
        let task = Task { await performScan() }
        scanTask = task
        await task.value
        scanTask = nil
    }

    private func performScan() async {
        phase = .scanning
        // Caches de apps abertos ficam de fora: apagar com o app rodando pode atrapalhar o app.
        let apps = NSWorkspace.shared.runningApplications
        let running = CleanupScanner.protectedNames(
            runningBundleIDs: apps.compactMap(\.bundleIdentifier),
            runningAppNames: apps.compactMap(\.localizedName)
        )
        let result = await Task.detached(priority: .userInitiated) {
            CleanupScanner().scan(protectedNames: running)
        }.value
        groups = result
        selection = CleanupSelection.safeDefaults(for: result)
        lastScan = Date()
        phase = .ready
    }

    /// Limpa o que está marcado.
    func cleanSelected() async {
        await clean(selection.items(in: groups), title: "Limpeza")
    }

    /// Limpa só o que é seguro por padrão (usado pelo Scan inteligente e pela limpeza agendada).
    @discardableResult
    func cleanSafeItems(title: String, rescan: Bool = false) async -> Int64 {
        if rescan || groups.isEmpty { await scan() }
        let items = CleanupSelection.safeDefaults(for: groups).items(in: groups)
        return await clean(items, title: title)
    }

    @discardableResult
    private func clean(_ items: [CleanupItem], title: String) async -> Int64 {
        guard !items.isEmpty else {
            phase = .done(freed: 0, failed: 0)
            return 0
        }
        phase = .cleaning
        let requests = items.compactMap { item -> CleanupExecutor.Request? in
            guard let rule = CleanupCatalog.rule(id: item.ruleID) else { return nil }
            return CleanupExecutor.Request(url: item.url, size: item.size, removal: rule.removal)
        }
        let outcome = await CleanupExecutor.remove(requests)
        if !outcome.historyItems.isEmpty {
            history.record(kind: .cleanup, title: "\(title): \(Formatting.bytes(outcome.freed)) liberados", items: outcome.historyItems)
        }
        let removed = Set(outcome.historyItems.map(\.originalPath))
        groups = groups.map { group in
            CleanupGroup(rule: group.rule, items: group.items.filter { !removed.contains($0.url.path) })
        }
        phase = .done(freed: outcome.freed, failed: outcome.failed.count)
        return outcome.freed
    }

    // MARK: - Arquivos grandes e repetidos

    func findFiles() async {
        guard !isSearchingFiles else { return }
        isSearchingFiles = true
        let home = FileManager.default.homeDirectoryForCurrentUser
        let result = await Task.detached(priority: .utility) { () -> ([FileEntry], [[FileEntry]]) in
            let files = FileFinders.walk(home: home)
            let large = files.filter { $0.size >= FileFinders.largeFileThreshold }.sorted { $0.size > $1.size }
            let duplicates = FileFinders.duplicateGroups(files, quickFingerprint: Self.quickFingerprint, fingerprint: Self.fingerprint)
            return (Array(large.prefix(200)), duplicates)
        }.value
        largeFiles = result.0
        duplicateGroups = result.1
        selectedFiles = []
        isSearchingFiles = false
    }

    var selectedFilesSize: Int64 {
        let all = largeFiles + duplicateGroups.flatMap { $0 }
        var seen = Set<URL>()
        return all.filter { selectedFiles.contains($0.url) && seen.insert($0.url).inserted }.reduce(0) { $0 + $1.size }
    }

    /// Marca todas as cópias, deixando o original (mais antigo) de cada grupo.
    func selectDuplicateCopies() {
        for group in duplicateGroups {
            for file in group.dropFirst() { selectedFiles.insert(file.url) }
        }
    }

    func trashSelectedFiles() async {
        let all = largeFiles + duplicateGroups.flatMap { $0 }
        var seen = Set<URL>()
        let chosen = all.filter { selectedFiles.contains($0.url) && seen.insert($0.url).inserted }
        let outcome = await CleanupExecutor.remove(chosen.map {
            CleanupExecutor.Request(url: $0.url, size: $0.size, removal: .trash)
        })
        if !outcome.historyItems.isEmpty {
            history.record(kind: .cleanup, title: "Arquivos para a Lixeira: \(Formatting.bytes(outcome.freed))", items: outcome.historyItems)
        }
        let removed = Set(outcome.historyItems.map { URL(fileURLWithPath: $0.originalPath) })
        largeFiles.removeAll { removed.contains($0.url) }
        duplicateGroups = duplicateGroups
            .map { $0.filter { !removed.contains($0.url) } }
            .filter { $0.count > 1 }
        selectedFiles.subtract(removed)
    }

    /// SHA-256 só dos primeiros 64 KB: separa rápido arquivos que não têm como ser iguais.
    nonisolated static func quickFingerprint(_ url: URL) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        guard let data = try? handle.read(upToCount: 64 * 1024) else { return nil }
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    /// SHA-256 do arquivo lido em partes (não carrega tudo na memória).
    nonisolated static func fingerprint(_ url: URL) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        var hasher = SHA256()
        while true {
            let chunk: Data?
            do {
                chunk = try handle.read(upToCount: 1 << 20)
            } catch {
                return nil
            }
            guard let chunk, !chunk.isEmpty else { break }
            hasher.update(data: chunk)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    func revealInFinder(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }
}
