import AppKit
import SwiftUI

@main
struct ChargeCapApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra {
            PopoverView()
                .environmentObject(appDelegate.model)
        } label: {
            MenuBarLabel(model: appDelegate.model)
        }
        .menuBarExtraStyle(.window)
    }
}

/// Dono do estado do app e da janela de boas-vindas.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private static let hasSeenWelcomeKey = "hasSeenWelcome"

    let model = AppModel()
    private var welcomeWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        model.start()
        if !UserDefaults.standard.bool(forKey: Self.hasSeenWelcomeKey) {
            showWelcome()
        }
    }

    /// Na primeira abertura, explica onde o app fica: menu bar apps não aparecem no Dock.
    private func showWelcome() {
        UserDefaults.standard.set(true, forKey: Self.hasSeenWelcomeKey)

        let view = WelcomeView { [weak self] in
            self?.welcomeWindow?.close()
        }
        .environmentObject(model)

        let window = NSWindow(contentViewController: NSHostingController(rootView: view))
        window.title = "Bem-vindo ao ChargeCap"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        welcomeWindow = window
    }
}

private struct MenuBarLabel: View {
    @ObservedObject var model: AppModel

    var body: some View {
        HStack(spacing: 4) {
            Image(nsImage: MenuBarIcon.image(percent: model.battery?.percent, limit: limitMarker))
            if let percent = model.battery?.percent {
                Text("\(percent)%")
            }
        }
    }

    /// A marca do limite só aparece quando a proteção está valendo.
    private var limitMarker: Int? {
        guard
            model.serviceState == .running,
            model.settings.isEnabled,
            !model.isTopUpActive,
            model.activeCalibration == nil
        else { return nil }
        return model.settings.chargeLimit
    }
}
