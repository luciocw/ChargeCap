import Foundation
import XCTest
@testable import MacCareCore

/// Disco de mentira: pasta → filhos.
struct FakeFileSystem: FileSystemReading {
    var tree: [String: [FileEntry]]

    func children(of directory: URL) -> [FileEntry] {
        tree[directory.standardizedFileURL.path] ?? []
    }
}

final class CleanupScannerTests: XCTestCase {
    let home = URL(fileURLWithPath: "/Users/teste")
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    func entry(_ path: String, size: Int64, daysOld: Double = 0) -> FileEntry {
        FileEntry(url: URL(fileURLWithPath: path), isDirectory: true, size: size, modifiedAt: now.addingTimeInterval(-daysOld * 86_400))
    }

    func testFindsOnlyChildrenOfRuleRoots() {
        let fileSystem = FakeFileSystem(tree: [
            "/Users/teste/Library/Caches": [
                entry("/Users/teste/Library/Caches/com.spotify.client", size: 500_000_000),
                entry("/Users/teste/Library/Caches/com.google.Chrome", size: 300_000_000)
            ]
        ])
        let scanner = CleanupScanner(fileSystem: fileSystem, home: home)
        let groups = scanner.scan(rules: [CleanupCatalog.rule(id: "user-caches")!], now: now)
        XCTAssertEqual(groups.count, 1)
        XCTAssertEqual(groups[0].items.count, 2)
        XCTAssertEqual(groups[0].totalSize, 800_000_000)
        XCTAssertEqual(groups[0].items.first?.url.lastPathComponent, "com.spotify.client", "maior primeiro")
    }

    func testSkipsNeverTouchAndRunningApps() {
        let fileSystem = FakeFileSystem(tree: [
            "/Users/teste/Library/Caches": [
                entry("/Users/teste/Library/Caches/com.apple.bird", size: 100),
                entry("/Users/teste/Library/Caches/CloudKit", size: 100),
                entry("/Users/teste/Library/Caches/com.tinyspeck.slackmacgap", size: 100),
                entry("/Users/teste/Library/Caches/com.figma.Desktop", size: 100)
            ]
        ])
        let scanner = CleanupScanner(fileSystem: fileSystem, home: home)
        let groups = scanner.scan(
            rules: [CleanupCatalog.rule(id: "user-caches")!],
            protectedNames: ["com.tinyspeck.slackmacgap"],
            now: now
        )
        XCTAssertEqual(groups[0].items.map(\.url.lastPathComponent), ["com.figma.Desktop"])
    }

    func testProtectsRunningAppsByVendorAndPrefix() {
        let names = CleanupScanner.protectedNames(
            runningBundleIDs: ["com.google.Chrome", "com.apple.Safari"],
            runningAppNames: ["Google Chrome", "Safari"]
        )
        XCTAssertTrue(names.contains("google"))
        XCTAssertFalse(names.contains("apple"), "a pasta de caches da Apple não fica toda protegida")
        let fileSystem = FakeFileSystem(tree: [
            "/Users/teste/Library/Caches": [
                entry("/Users/teste/Library/Caches/Google", size: 100),
                entry("/Users/teste/Library/Caches/com.google.Chrome.helper", size: 100),
                entry("/Users/teste/Library/Caches/com.apple.Safari", size: 100),
                entry("/Users/teste/Library/Caches/com.apple.Music", size: 100)
            ]
        ])
        let groups = CleanupScanner(fileSystem: fileSystem, home: home)
            .scan(rules: [CleanupCatalog.rule(id: "user-caches")!], protectedNames: names, now: now)
        XCTAssertEqual(groups[0].items.map(\.url.lastPathComponent), ["com.apple.Music"])
    }

    func testRespectsMinimumAge() {
        let fileSystem = FakeFileSystem(tree: [
            "/Users/teste/Downloads": [
                entry("/Users/teste/Downloads/novo.dmg", size: 100, daysOld: 10),
                entry("/Users/teste/Downloads/velho.dmg", size: 100, daysOld: 120)
            ]
        ])
        let scanner = CleanupScanner(fileSystem: fileSystem, home: home)
        let groups = scanner.scan(rules: [CleanupCatalog.rule(id: "old-downloads")!], now: now)
        XCTAssertEqual(groups[0].items.map(\.url.lastPathComponent), ["velho.dmg"])
    }

    func testSkipsEmptyItems() {
        let fileSystem = FakeFileSystem(tree: [
            "/Users/teste/Library/Logs": [entry("/Users/teste/Library/Logs/vazio", size: 0, daysOld: 30)]
        ])
        let groups = CleanupScanner(fileSystem: fileSystem, home: home)
            .scan(rules: [CleanupCatalog.rule(id: "user-logs")!], now: now)
        XCTAssertTrue(groups[0].items.isEmpty)
    }

    func testSafeDefaultsSelection() {
        let safe = CleanupRule(id: "a", category: .appCaches, title: "", explanation: "", roots: [], removal: .delete, isSafeByDefault: true)
        let review = CleanupRule(id: "b", category: .downloads, title: "", explanation: "", roots: [], removal: .trash, isSafeByDefault: false)
        let groups = [
            CleanupGroup(rule: safe, items: [CleanupItem(url: URL(fileURLWithPath: "/a/1"), size: 10, ruleID: "a")]),
            CleanupGroup(rule: review, items: [CleanupItem(url: URL(fileURLWithPath: "/b/1"), size: 99, ruleID: "b")])
        ]
        var selection = CleanupSelection.safeDefaults(for: groups)
        XCTAssertEqual(selection.totalSize(in: groups), 10)

        selection.setRule("b", selected: true)
        XCTAssertEqual(selection.totalSize(in: groups), 109)

        selection.setItem(URL(fileURLWithPath: "/b/1"), selected: false)
        XCTAssertEqual(selection.totalSize(in: groups), 10)
    }

    func testCatalogIsConsistent() {
        let ids = CleanupCatalog.rules.map(\.id)
        XCTAssertEqual(ids.count, Set(ids).count, "ids repetidos")
        for rule in CleanupCatalog.rules {
            XCTAssertFalse(rule.roots.isEmpty, rule.id)
            XCTAssertFalse(rule.title.isEmpty, rule.id)
            // Nada fora da pasta pessoal pode ir para a Lixeira do usuário sem passar pela política.
            for root in rule.roots where root.isSystemPath {
                let sample = root.raw + "/exemplo"
                XCTAssertEqual(PrivilegedPathPolicy.validate(sample), .allowed, "regra \(rule.id) fora da política")
            }
        }
        // O que apaga de vez nunca é a pasta Downloads ou Documentos.
        for rule in CleanupCatalog.rules where rule.removal == .delete {
            XCTAssertFalse(rule.roots.contains { $0.raw.hasPrefix("~/Downloads") || $0.raw.hasPrefix("~/Documents") }, rule.id)
        }
    }

    func testPathTemplateResolution() {
        XCTAssertEqual(PathTemplate("~/Library/Caches").resolve(home: home).path, "/Users/teste/Library/Caches")
        XCTAssertEqual(PathTemplate("/Library/Caches").resolve(home: home).path, "/Library/Caches")
        XCTAssertTrue(PathTemplate("/Library/Caches").isSystemPath)
        XCTAssertFalse(PathTemplate("~/.Trash").isSystemPath)
    }
}

final class DuplicateFinderTests: XCTestCase {
    func file(_ name: String, size: Int64, age: Double) -> FileEntry {
        FileEntry(url: URL(fileURLWithPath: "/u/\(name)"), isDirectory: false, size: size, modifiedAt: Date(timeIntervalSince1970: age))
    }

    func testGroupsBySizeThenContent() {
        let files = [
            file("a.mov", size: 5_000_000, age: 2),
            file("a copia.mov", size: 5_000_000, age: 3),
            file("b.mov", size: 5_000_000, age: 1),
            file("pequeno.txt", size: 10, age: 1),
            file("pequeno2.txt", size: 10, age: 1)
        ]
        let prints = ["/u/a.mov": "X", "/u/a copia.mov": "X", "/u/b.mov": "Y"]
        let groups = FileFinders.duplicateGroups(files) { prints[$0.path] }
        XCTAssertEqual(groups.count, 1)
        XCTAssertEqual(groups[0].map(\.name), ["a.mov", "a copia.mov"], "o mais antigo primeiro")
        XCTAssertEqual(FileFinders.reclaimableSize(groups), 5_000_000)
    }

    func testQuickPassAvoidsReadingDifferentFiles() {
        let files = [file("x.iso", size: 9_000_000, age: 1), file("y.iso", size: 9_000_000, age: 2)]
        var fullReads = 0
        let groups = FileFinders.duplicateGroups(
            files,
            quickFingerprint: { $0.lastPathComponent },
            fingerprint: { _ in fullReads += 1; return "igual" }
        )
        XCTAssertTrue(groups.isEmpty)
        XCTAssertEqual(fullReads, 0, "começos diferentes: não lê o arquivo inteiro")
    }
}
