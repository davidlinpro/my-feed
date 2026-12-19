import Foundation
import UserNotifications
import FeedKit

/// Posts local notifications for serious alerts, at most once per alert.
@MainActor
final class AlertNotifier {
    private let defaults: UserDefaults
    private let center = UNUserNotificationCenter.current()
    private static let ledgerKey = "alerts.notifiedLedger"
    private var didRequestPermission = false

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func requestPermissionIfNeeded() async {
        guard !didRequestPermission else { return }
        didRequestPermission = true
        _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
    }

    func notify(about result: AlertService.Result, policy: NotificationPolicy) async {
        var ledger = loadLedger()
        ledger.prune()
        let alerts = policy.alertsToNotify(result, alreadyNotified: ledger.ids)
        guard !alerts.isEmpty else { return }

        await requestPermissionIfNeeded()
        for alert in alerts.prefix(3) { // Don't flood the user after being offline.
            let content = UNMutableNotificationContent()
            content.title = Self.title(for: alert)
            content.body = alert.detail
            content.sound = .default
            content.threadIdentifier = "alerts"
            if let url = alert.url { content.userInfo = ["url": url.absoluteString] }
            let request = UNNotificationRequest(identifier: alert.id, content: content, trigger: nil)
            try? await center.add(request)
        }
        ledger.record(alerts.map(\.id))
        saveLedger(ledger)
    }

    static func title(for alert: HazardAlert) -> String {
        if let miles = alert.distanceMiles {
            return "\(alert.title) · \(Int(miles.rounded())) mi away"
        }
        return alert.source == "NWS" ? "\(alert.title) for your area" : alert.title
    }

    private func loadLedger() -> NotifiedLedger {
        defaults.data(forKey: Self.ledgerKey).flatMap { try? JSONDecoder().decode(NotifiedLedger.self, from: $0) }
            ?? NotifiedLedger()
    }

    private func saveLedger(_ ledger: NotifiedLedger) {
        if let data = try? JSONEncoder().encode(ledger) { defaults.set(data, forKey: Self.ledgerKey) }
    }
}
