import XCTest
@testable import BrizzaCore

final class PrivilegedPathPolicyTests: XCTestCase {
    func allowed(_ path: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(PrivilegedPathPolicy.validate(path), .allowed, path, file: file, line: line)
    }

    func denied(_ path: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertNotEqual(PrivilegedPathPolicy.validate(path), .allowed, path, file: file, line: line)
    }

    func testAllowsThirdPartySystemItems() {
        allowed("/Library/Caches/com.microsoft.autoupdate2")
        allowed("/Library/Logs/DiagnosticReports/app.crash")
        allowed("/Library/Application Support/Adobe")
        allowed("/Applications/Zoom.app")
        allowed("/Library/LaunchDaemons/com.docker.vmnetd.plist")
        allowed("/Library/PrivilegedHelperTools/com.docker.vmnetd")
    }

    func testDeniesSystemAndApple() {
        denied("/")
        denied("/System/Library/Caches/x")
        denied("/usr/bin/ls")
        denied("/bin")
        denied("/Library/Caches")
        denied("/Library/Caches/")
        denied("/Library/Caches/com.apple.iconservices")
        denied("/Library/LaunchDaemons/com.apple.foo.plist")
        denied("/Applications/Utilities/Terminal.app")
        denied("/Library/Apple/System")
        denied("/Users/teste/Documents")
        denied("relative/path")
        denied("/Library/Caches/../../System")
        denied("/Library/Application Support/BrizzaCare/settings.json")
        denied("/Library/Application Support/BrizzaCare/Desativados/x.plist")
    }

    func testAllowsOwnQuarantineCleanup() {
        allowed("/Library/Application Support/BrizzaCare/Quarentena/lote")
    }

    func testLaunchItemPolicy() {
        XCTAssertEqual(PrivilegedPathPolicy.validateLaunchItem("/Library/LaunchAgents/com.adobe.agent.plist"), .allowed)
        XCTAssertEqual(PrivilegedPathPolicy.validateLaunchItem("/Library/LaunchDaemons/com.docker.vmnetd.plist"), .allowed)
        XCTAssertNotEqual(PrivilegedPathPolicy.validateLaunchItem("/Library/LaunchDaemons/com.apple.x.plist"), .allowed)
        XCTAssertNotEqual(PrivilegedPathPolicy.validateLaunchItem("/Library/LaunchDaemons/com.luciocw.brizzacare.helper.plist"), .allowed)
        XCTAssertNotEqual(PrivilegedPathPolicy.validateLaunchItem("/Library/LaunchDaemons/../x.plist"), .allowed)
        XCTAssertNotEqual(PrivilegedPathPolicy.validateLaunchItem("/etc/x.plist"), .allowed)
        XCTAssertNotEqual(PrivilegedPathPolicy.validateLaunchItem("/Library/LaunchAgents/x.txt"), .allowed)
    }

    func testDisabledLaunchItemNames() {
        let stored = DisabledLaunchItemName.storedName(forOriginalPath: "/Library/LaunchDaemons/com.docker.vmnetd.plist")
        XCTAssertEqual(stored, "LaunchDaemons__com.docker.vmnetd.plist")
        XCTAssertEqual(DisabledLaunchItemName.originalPath(forStoredName: stored), "/Library/LaunchDaemons/com.docker.vmnetd.plist")
        XCTAssertNil(DisabledLaunchItemName.originalPath(forStoredName: "System__x.plist"))
        XCTAssertNil(DisabledLaunchItemName.originalPath(forStoredName: "semseparador.plist"))
    }
}

final class LeftoverMatcherTests: XCTestCase {
    let spotify = InstalledApp(
        url: URL(fileURLWithPath: "/Applications/Spotify.app"),
        name: "Spotify",
        bundleIdentifier: "com.spotify.client",
        size: 1,
        isAppleApp: false
    )

    func testMatchesByBundleIdentifierAndName() {
        XCTAssertTrue(LeftoverMatcher.matches(itemName: "com.spotify.client", app: spotify))
        XCTAssertTrue(LeftoverMatcher.matches(itemName: "com.spotify.client.plist", app: spotify))
        XCTAssertTrue(LeftoverMatcher.matches(itemName: "com.spotify.client.savedState", app: spotify))
        XCTAssertTrue(LeftoverMatcher.matches(itemName: "com.spotify.client.helper", app: spotify))
        XCTAssertTrue(LeftoverMatcher.matches(itemName: "Spotify", app: spotify))
        XCTAssertTrue(LeftoverMatcher.matches(itemName: "ABCDE12345.com.spotify.client", app: spotify))
    }

    func testDoesNotMatchSimilarNames() {
        XCTAssertFalse(LeftoverMatcher.matches(itemName: "com.spotify.clientx", app: spotify))
        XCTAssertFalse(LeftoverMatcher.matches(itemName: "SpotifyHelperOutro", app: spotify))
        let notes = InstalledApp(url: URL(fileURLWithPath: "/Applications/Bear.app"), name: "Bear", bundleIdentifier: "net.shinyfrog.bear", size: 1, isAppleApp: false)
        XCTAssertFalse(LeftoverMatcher.matches(itemName: "Bear", app: notes), "nome curto demais só vale pelo bundle ID")
    }

    func testOrphans() {
        let installed: Set<String> = ["com.spotify.client"]
        XCTAssertTrue(LeftoverMatcher.isOrphan(itemName: "com.zoom.xos", installedBundleIDs: installed))
        XCTAssertFalse(LeftoverMatcher.isOrphan(itemName: "com.spotify.client", installedBundleIDs: installed))
        XCTAssertFalse(LeftoverMatcher.isOrphan(itemName: "com.spotify.client.helper", installedBundleIDs: installed))
        XCTAssertFalse(LeftoverMatcher.isOrphan(itemName: "com.apple.Safari", installedBundleIDs: installed))
        XCTAssertFalse(LeftoverMatcher.isOrphan(itemName: "Google", installedBundleIDs: installed))
        XCTAssertFalse(LeftoverMatcher.isOrphan(itemName: "something.weird.name", installedBundleIDs: installed))
    }
}
