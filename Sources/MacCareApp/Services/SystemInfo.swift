import AppKit
import IOKit
import Foundation

/// Informações do Mac para mostrar e para decidir o que aparece.
enum SystemInfo {
    static var isAppleSilicon: Bool {
        var value: Int32 = 0
        var size = MemoryLayout<Int32>.size
        // Em Rosetta também diz a verdade: "hw.optional.arm64" existe nos Macs Apple.
        return sysctlbyname("hw.optional.arm64", &value, &size, nil, 0) == 0 && value == 1
    }

    static var chipDescription: String {
        isAppleSilicon ? "Apple Silicon" : "Intel"
    }

    static var modelName: String {
        let identifier = sysctlString("hw.model") ?? "Mac"
        if identifier.hasPrefix("MacBookPro") { return "MacBook Pro" }
        if identifier.hasPrefix("MacBookAir") { return "MacBook Air" }
        if identifier.hasPrefix("MacBook") { return "MacBook" }
        if identifier.hasPrefix("Macmini") { return "Mac mini" }
        if identifier.hasPrefix("iMac") { return "iMac" }
        if identifier.hasPrefix("MacPro") { return "Mac Pro" }
        if identifier.hasPrefix("Mac") { return "Mac" }
        return identifier
    }

    static var systemVersion: String {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        return "macOS \(version.majorVersion).\(version.minorVersion)"
    }

    static var hasInternalBattery: Bool {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        defer { if service != IO_OBJECT_NULL { IOObjectRelease(service) } }
        return service != IO_OBJECT_NULL
    }

    static var physicalMemory: UInt64 { ProcessInfo.processInfo.physicalMemory }

    private static func sysctlString(_ name: String) -> String? {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buffer = [CChar](repeating: 0, count: size)
        guard sysctlbyname(name, &buffer, &size, nil, 0) == 0 else { return nil }
        return String(cString: buffer)
    }

    /// O app consegue ler as pastas protegidas (Mail, Safari)? Sem isso a limpeza fica parcial.
    static var hasFullDiskAccess: Bool {
        let probe = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Containers/com.apple.stocks")
        let safari = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Safari")
        for url in [safari, probe] where FileManager.default.fileExists(atPath: url.path) {
            return (try? FileManager.default.contentsOfDirectory(atPath: url.path)) != nil
        }
        return false
    }

    static func openFullDiskAccessSettings() {
        open("x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")
    }

    static func open(_ address: String) {
        guard let url = URL(string: address) else { return }
        NSWorkspace.shared.open(url)
    }
}
