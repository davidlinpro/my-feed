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

    /// Posts a sample notification so the user can see what alerts look like.
    /// Returns a message to show when notifications are turned off.
    static func sendTest() async -> String? {
        let center = UNUserNotificationCenter.current()
        var status = await center.notificationSettings().authorizationStatus
        if status == .notDetermined {
            _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
            status = await center.notificationSettings().authorizationStatus
        }
        guard status == .authorized || status == .provisional else {
            return "Notifications are turned off for My Top Feed. Turn them on in System Settings → Notifications."
        }
        let content = UNMutableNotificationContent()
        content.title = "Test: M4.8 earthquake · 31 mi away"
        content.body = "This is what an alert near you looks like. No action needed."
        content.sound = .default
        content.threadIdentifier = "alerts"
        let request = UNNotificationRequest(identifier: "test-\(UUID())", content: content,
                                            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 2, repeats: false))
        do {
            try await center.add(request)
            return nil
        } catch {
            return "Couldn't send the test notification: \(error.localizedDescription)"
        }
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
