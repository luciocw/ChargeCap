import AppKit
import Foundation

/// Onde o Brizza Care aparece. Por padrão, só na barra de menus (sem ícone no Dock),
/// trabalhando em segundo plano; a janela completa abre pela barra de menus.
@MainActor
enum AppPresence {
    static let showsInDockKey = "mostrarNoDock"

    static var showsInDock: Bool {
        UserDefaults.standard.bool(forKey: showsInDockKey)
    }

    static func setShowsInDock(_ value: Bool) {
        UserDefaults.standard.set(value, forKey: showsInDockKey)
        apply()
    }

    static func apply() {
        NSApp.setActivationPolicy(showsInDock ? .regular : .accessory)
    }

    /// Fecha a janela principal aberta automaticamente ao iniciar, quando o app mora só na barra de menus.
    static func closeLaunchWindowIfNeeded() {
        guard !showsInDock else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            for window in NSApp.windows where window.isVisible && window.canBecomeMain {
                window.close()
            }
        }
    }

    /// Traz o app para a frente (no modo barra de menus ele não tem ícone no Dock).
    static func bringToFront() {
        NSApp.activate(ignoringOtherApps: true)
    }

    /// Abre a janela de Ajustes, também quando o app não tem menu próprio.
    static func openSettings() {
        bringToFront()
        if !NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil) {
            NSApp.sendAction(Selector(("showPreferencesWindow:")), to: nil, from: nil)
        }
    }
}
