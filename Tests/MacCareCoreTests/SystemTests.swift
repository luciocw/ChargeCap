import XCTest
@testable import MacCareCore

final class FormattingTests: XCTestCase {
    func testBytes() {
        XCTAssertEqual(Formatting.bytes(0), "Zero KB")
        XCTAssertEqual(Formatting.bytes(512), "512 bytes")
        XCTAssertEqual(Formatting.bytes(8_600_000_000), "8,6 GB")
        XCTAssertEqual(Formatting.bytes(512_000_000), "512 MB")
        XCTAssertEqual(Formatting.bytes(4_000_000_000), "4 GB")
        XCTAssertEqual(Formatting.bytes(1_500_000_000_000), "1,5 TB")
    }

    func testRelative() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        XCTAssertEqual(Formatting.relative(from: now, to: now), "agora")
        XCTAssertEqual(Formatting.relative(from: now.addingTimeInterval(-60), to: now), "há 1 minuto")
        XCTAssertEqual(Formatting.relative(from: now.addingTimeInterval(-7200), to: now), "há 2 horas")
        XCTAssertEqual(Formatting.relative(from: now.addingTimeInterval(-3 * 86_400), to: now), "há 3 dias")
    }

    func testPercent() {
        XCTAssertEqual(Formatting.percent(0.183), "18%")
        XCTAssertEqual(Formatting.percent(1.5), "100%")
    }
}

final class SecurityParsersTests: XCTestCase {
    func testParsers() {
        XCTAssertEqual(SecurityParsers.fileVault("FileVault is On.").state, .ok)
        XCTAssertEqual(SecurityParsers.fileVault("FileVault is Off.").state, .attention)
        XCTAssertEqual(SecurityParsers.fileVault(nil).state, .unknown)
        XCTAssertEqual(SecurityParsers.firewall("Firewall is enabled. (State = 1)").state, .ok)
        XCTAssertEqual(SecurityParsers.firewall("Firewall is disabled. (State = 0)").state, .attention)
        XCTAssertEqual(SecurityParsers.gatekeeper("assessments enabled").state, .ok)
        XCTAssertEqual(SecurityParsers.systemIntegrity("System Integrity Protection status: enabled.").state, .ok)
        XCTAssertEqual(SecurityParsers.systemIntegrity("System Integrity Protection status: disabled.").state, .attention)
        XCTAssertEqual(SecurityParsers.xprotect(version: "5300").state, .ok)
    }

    func testTimeMachine() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 5, hour: 12))!
        let recent = SecurityParsers.timeMachine(
            latestBackupOutput: "/Volumes/Backup/Backups.backupdb/Mac/2026-12-03-101500",
            now: now,
            calendar: calendar
        )
        XCTAssertEqual(recent.state, .ok)
        let old = SecurityParsers.timeMachine(latestBackupOutput: "2026-11-01-090000.backup", now: now, calendar: calendar)
        XCTAssertEqual(old.state, .attention)
        // Sem data por falta de permissão: não acusa falta de backup.
        XCTAssertEqual(SecurityParsers.timeMachine(latestBackupOutput: nil, now: now).state, .unknown)
        XCTAssertEqual(SecurityParsers.timeMachine(latestBackupOutput: "lixo", destinationOutput: "Name: Backup", now: now).state, .unknown)
        // Sem disco configurado: aí sim é aviso.
        XCTAssertEqual(
            SecurityParsers.timeMachine(latestBackupOutput: nil, destinationOutput: "tmutil: No destinations configured.", now: now).state,
            .attention
        )
    }
}

final class MonitorMathTests: XCTestCase {
    func testCPUUsage() {
        let a = CPUTicks(user: 100, system: 50, idle: 850, nice: 0)
        let b = CPUTicks(user: 200, system: 100, idle: 1700, nice: 0)
        XCTAssertEqual(CPUTicks.usage(from: a, to: b), 0.15, accuracy: 0.0001)
        XCTAssertEqual(CPUTicks.usage(from: a, to: a), 0)
    }

    func testMemory() {
        let stats = MemoryStats.from(pageSize: 4096, internalPages: 1000, purgeablePages: 200, wiredPages: 100, compressedPages: 50, total: 8_000_000)
        XCTAssertEqual(stats.app, 800 * 4096)
        XCTAssertEqual(stats.used, (800 + 100 + 50) * 4096)
    }

    func testSensorDecoding() {
        // sp78: 0x2D 0x80 = 45,5 °C
        XCTAssertEqual(SensorDecoding.temperature([0x2D, 0x80])!, 45.5, accuracy: 0.001)
        // float 52,0 em little-endian
        let bits = Float(52).bitPattern
        let bytes = [UInt8(bits & 0xFF), UInt8((bits >> 8) & 0xFF), UInt8((bits >> 16) & 0xFF), UInt8(bits >> 24)]
        XCTAssertEqual(SensorDecoding.temperature(bytes)!, 52, accuracy: 0.001)
        XCTAssertNil(SensorDecoding.temperature([0, 0]), "0 °C não é plausível")
        // fpe2: 2000 rpm = 0x1F 0x40
        XCTAssertEqual(SensorDecoding.fanSpeed([0x1F, 0x40])!, 2000, accuracy: 0.5)
    }

    func testRollingSeries() {
        var series = RollingSeries(capacity: 3)
        [1, 2, 3, 4].forEach { series.append(Double($0)) }
        XCTAssertEqual(series.values, [2, 3, 4])
    }
}

final class LaunchItemTests: XCTestCase {
    func testParse() throws {
        let plist: [String: Any] = [
            "Label": "com.docker.helper",
            "ProgramArguments": ["/Applications/Docker.app/Contents/MacOS/com.docker.helper", "--x"]
        ]
        let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        let item = try XCTUnwrap(LaunchItem.parse(data: data, url: URL(fileURLWithPath: "/x.plist"), scope: .user, isEnabled: true))
        XCTAssertEqual(item.label, "com.docker.helper")
        XCTAssertEqual(item.displayName, "Docker")
        XCTAssertTrue(item.isEnabled)
        XCTAssertFalse(item.isApple)
    }

    func testDisabledInFileAndInvalid() throws {
        let plist: [String: Any] = ["Label": "com.empresa.sincronizador", "Program": "/usr/local/bin/sync", "Disabled": true]
        let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        let item = try XCTUnwrap(LaunchItem.parse(data: data, url: URL(fileURLWithPath: "/x.plist"), scope: .systemDaemon, isEnabled: true))
        XCTAssertFalse(item.isEnabled)
        XCTAssertEqual(item.displayName, "Sincronizador")
        XCTAssertNil(LaunchItem.parse(data: Data("lixo".utf8), url: URL(fileURLWithPath: "/y.plist"), scope: .user, isEnabled: true))
    }
}

final class MaintenanceTaskTests: XCTestCase {
    func testCommandsAreAbsoluteAndFixed() {
        for task in MaintenanceTask.allCases {
            XCTAssertFalse(task.commands.isEmpty, task.rawValue)
            for command in task.commands {
                XCTAssertTrue(command.first?.hasPrefix("/") == true, "\(task.rawValue) usa caminho absoluto")
            }
            XCTAssertFalse(task.title.isEmpty)
        }
    }
}

final class ScanSummaryTests: XCTestCase {
    func testHealthAndScore() {
        let good = ScanSummary(cleanableBytes: 0, securityWarnings: 0, diskFreeFraction: 0.5, memoryUsedFraction: 0.4, batteryHealthPercent: 90)
        XCTAssertEqual(good.health, .good)
        XCTAssertEqual(good.score, 100)
        XCTAssertEqual(good.headline, "Seu Mac está em boa forma")

        let busy = ScanSummary(cleanableBytes: 8_600_000_000, securityWarnings: 2, diskFreeFraction: 0.1, memoryUsedFraction: 0.5, batteryHealthPercent: 84)
        XCTAssertEqual(busy.health, .fair)
        XCTAssertLessThan(busy.score, 85)
        XCTAssertTrue(busy.subtitle.contains("8,6 GB"))

        let full = ScanSummary(cleanableBytes: 0, securityWarnings: 0, diskFreeFraction: 0.02, memoryUsedFraction: nil, batteryHealthPercent: nil)
        XCTAssertEqual(full.health, .poor)
    }
}

final class HistoryStoreTests: XCTestCase {
    func testAppendLimitAndRestore() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = HistoryStore(fileURL: url)
        let entry = HistoryEntry(
            date: Date(),
            kind: .cleanup,
            title: "Limpeza",
            items: [HistoryItem(originalPath: "/a", movedToPath: "/Trash/a", size: 10), HistoryItem(originalPath: "/b", movedToPath: nil, size: 5)]
        )
        try store.append(entry)
        XCTAssertEqual(store.load().first?.bytesFreed, 15)
        XCTAssertTrue(store.load().first?.canUndo == true)
        try store.markRestored(entry.id, at: Date())
        XCTAssertFalse(store.load().first?.canUndo == true)

        for index in 0..<(HistoryStore.limit + 5) {
            try store.append(HistoryEntry(date: Date(), kind: .maintenance, title: "\(index)", items: []))
        }
        XCTAssertEqual(store.load().count, HistoryStore.limit)
    }
}
