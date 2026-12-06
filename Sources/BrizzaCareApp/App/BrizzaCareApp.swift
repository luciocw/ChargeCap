import AppKit
import SwiftUI

@main
struct BrizzaCareApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Window("Brizza Care", id: "main") {
            ContentView()
                .environmentObject(appDelegate.state)
                .environmentObject(appDelegate.state.battery)
                .frame(minWidth: 940, minHeight: 640)
        }
        .defaultSize(width: 1120, height: 740)

        MenuBarExtra {
            MenuBarView()
                .environmentObject(appDelegate.state)
                .environmentObject(appDelegate.state.battery)
        } label: {
            MenuBarLabel(state: appDelegate.state, battery: appDelegate.state.battery)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .environmentObject(appDelegate.state)
                .environmentObject(appDelegate.state.battery)
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let state = AppState()

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppPresence.apply()
        // Na primeira vez a janela fica aberta para as boas-vindas.
        if !state.showsOnboarding {
            AppPresence.closeLaunchWindowIfNeeded()
        }
        state.start()
    }

    /// Fechar a janela não fecha o app: ele continua na barra de menus.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}

private struct MenuBarLabel: View {
    @ObservedObject var state: AppState
    @ObservedObject var battery: BatteryModel

    var body: some View {
        if state.hasBattery, let percent = battery.battery?.percent {
            HStack(spacing: 4) {
                Image(nsImage: MenuBarIcon.image(percent: percent, limit: limitMarker))
                Text("\(percent)%")
            }
        } else {
            Image(systemName: "heart.text.square")
        }
    }

    private var limitMarker: Int? {
        guard
            battery.serviceState == .running,
            battery.settings.isEnabled,
            !battery.isTopUpActive,
            battery.activeCalibration == nil
        else { return nil }
        return battery.settings.chargeLimit
    }
}
