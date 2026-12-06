import Foundation
import MacCareCore

/// Painel de segurança: só lê o estado do macOS e aponta onde ajustar.
@MainActor
final class SecurityModel: ObservableObject {
    @Published private(set) var checks: [SecurityCheck] = []
    @Published private(set) var isChecking = false
    @Published private(set) var lastCheck: Date?

    var warnings: [SecurityCheck] { checks.filter { $0.state == .attention } }

    func refresh() async {
        guard !isChecking else { return }
        isChecking = true
        async let fileVault = Shell.run(["/usr/bin/fdesetup", "status"])
        async let firewall = Shell.run(["/usr/libexec/ApplicationFirewall/socketfilterfw", "--getglobalstate"])
        async let gatekeeper = Shell.run(["/usr/sbin/spctl", "--status"])
        async let sip = Shell.run(["/usr/bin/csrutil", "status"])
        async let backup = Shell.run(["/usr/bin/tmutil", "latestbackup"])
        async let destination = Shell.run(["/usr/bin/tmutil", "destinationinfo"])

        let xprotectVersion = Self.xprotectVersion()
        let results = await (fileVault, firewall, gatekeeper, sip, backup, destination)
        let now = Date()
        checks = [
            SecurityParsers.fileVault(results.0.text),
            SecurityParsers.firewall(results.1.text),
            SecurityParsers.gatekeeper(results.2.text),
            SecurityParsers.systemIntegrity(results.3.text),
            SecurityParsers.xprotect(version: xprotectVersion),
            SecurityParsers.timeMachine(
                latestBackupOutput: results.4.succeeded ? results.4.text : nil,
                destinationOutput: results.5.text,
                now: now
            )
        ]
        lastCheck = now
        isChecking = false
    }

    nonisolated static func xprotectVersion() -> String? {
        let candidates = [
            "/Library/Apple/System/Library/CoreServices/XProtect.bundle/Contents/Info.plist",
            "/System/Library/CoreServices/XProtect.bundle/Contents/Info.plist"
        ]
        for path in candidates {
            if let dictionary = NSDictionary(contentsOfFile: path),
               let version = dictionary["CFBundleShortVersionString"] as? String {
                return version
            }
        }
        return nil
    }
}
