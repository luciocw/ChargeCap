import ChargeCapCore
import Foundation
import UserNotifications

/// Envia notificações do macOS. Só funciona com o app empacotado (Brizza Care.app).
final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    private let center: UNUserNotificationCenter?

    override init() {
        // Fora de um .app (ex.: `swift run`) o centro de notificações não existe.
        center = Bundle.main.bundleIdentifier == nil ? nil : UNUserNotificationCenter.current()
        super.init()
        center?.delegate = self
    }

    func requestAuthorization() async {
        guard let center else { return }
        do {
            _ = try await center.requestAuthorization(options: [.alert, .sound])
        } catch {
            // Sem permissão o app funciona igual, só não avisa.
        }
    }

    func send(_ alert: BatteryAlert) {
        let text = StatusPresenter.notificationText(for: alert)
        send(title: text.title, body: text.body)
    }

    /// Aviso simples (limpeza agendada, relatório semanal).
    func send(title: String, body: String) {
        guard let center else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        center.add(request) { _ in }
    }

    /// Mostra o aviso mesmo quando a janela do app está aberta.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }
}
