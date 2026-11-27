import Foundation
import UserNotifications

/// 通知は、SOSを送ったあとの「まだ返事がありません」だけ。
/// 送るたびに許可を確かめ、断られたら静かにあきらめる。
@MainActor
final class NotificationScheduler: ObservableObject {
    static let followUpDelay: TimeInterval = 10 * 60
    static let followUpID = "ncr.sos.followup"

    @Published private(set) var status: UNAuthorizationStatus = .notDetermined

    func refreshAuthorization() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        status = settings.authorizationStatus
    }

    var isAuthorized: Bool {
        switch status {
        case .authorized, .provisional, .ephemeral:
            return true
        default:
            return false
        }
    }

    @discardableResult
    func requestAuthorizationIfNeeded() async -> Bool {
        await refreshAuthorization()
        switch status {
        case .authorized, .provisional, .ephemeral:
            return true
        case .denied:
            return false
        case .notDetermined:
            let granted = (try? await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound])) ?? false
            await refreshAuthorization()
            return granted
        @unknown default:
            return false
        }
    }

    /// SOSの10分後に、まだ返事がないことを知らせる。
    @discardableResult
    func scheduleSOSFollowUp(sentAt: Date = Date()) async -> Bool {
        guard await requestAuthorizationIfNeeded() else { return false }

        let content = UNMutableNotificationContent()
        content.title = RescueText.followUpTitle
        content.body = RescueText.followUpBody(sentAt: sentAt)
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: Self.followUpDelay, repeats: false)
        let request = UNNotificationRequest(identifier: Self.followUpID, content: content, trigger: trigger)

        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [Self.followUpID])
        do {
            try await UNUserNotificationCenter.current().add(request)
            return true
        } catch {
            return false
        }
    }

    func cancelFollowUp() {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [Self.followUpID])
    }
}

/// アプリを開いたままでも通知を出す。
final class NotificationBridge: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationBridge()

    static func install() {
        UNUserNotificationCenter.current().delegate = shared
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .list]
    }
}
