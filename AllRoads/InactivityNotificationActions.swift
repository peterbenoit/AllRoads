import UIKit
import UserNotifications

enum InactivityNotificationActions {
    static let categoryIdentifier = "DRIVE_INACTIVITY"
    static let keepRecordingIdentifier = "KEEP_RECORDING"
    static let finishDriveIdentifier = "FINISH_DRIVE"
    static let responseReceived = Notification.Name("InactivityNotificationResponseReceived")

    private static let pendingActionKey = "pending-inactivity-notification-action"

    static func register() {
        let keepRecording = UNNotificationAction(
            identifier: keepRecordingIdentifier,
            title: "Keep Recording"
        )
        let finishDrive = UNNotificationAction(
            identifier: finishDriveIdentifier,
            title: "Finish Drive",
            options: [.destructive]
        )
        let category = UNNotificationCategory(
            identifier: categoryIdentifier,
            actions: [keepRecording, finishDrive],
            intentIdentifiers: []
        )
        UNUserNotificationCenter.current().setNotificationCategories([category])
    }

    static func storePending(_ identifier: String) {
        UserDefaults.standard.set(identifier, forKey: pendingActionKey)
    }

    static func takePending() -> String? {
        let identifier = UserDefaults.standard.string(forKey: pendingActionKey)
        UserDefaults.standard.removeObject(forKey: pendingActionKey)
        return identifier
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        InactivityNotificationActions.register()
        return true
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let identifier = response.actionIdentifier
        if identifier == InactivityNotificationActions.keepRecordingIdentifier ||
            identifier == InactivityNotificationActions.finishDriveIdentifier {
            InactivityNotificationActions.storePending(identifier)
            DispatchQueue.main.async {
                NotificationCenter.default.post(name: InactivityNotificationActions.responseReceived, object: nil)
            }
        }
        completionHandler()
    }
}
