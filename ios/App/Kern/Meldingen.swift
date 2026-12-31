import UIKit
import UserNotifications

/// Alleen lokale meldingen, voor de herinnering bij vertrek. Er is geen push en dus geen code van dit toestel bij Apple of bij ons.
@MainActor enum Meldingen {
    static func vraag() async -> Bool {
        let c = UNUserNotificationCenter.current()
        switch await c.notificationSettings().authorizationStatus {
        case .notDetermined: return (try? await c.requestAuthorization(options: [.alert, .sound])) == true
        case .denied: return false
        default: return true
        }
    }
}
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ a: UIApplication, didFinishLaunchingWithOptions o: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool { UNUserNotificationCenter.current().delegate = self; return true }
    func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification) async -> UNNotificationPresentationOptions { [.banner, .sound, .list] }
    func userNotificationCenter(_ c: UNUserNotificationCenter, didReceive r: UNNotificationResponse) async {
        guard let s = r.notification.request.content.userInfo["url"] as? String, let u = URL(string: s) else { return }
        await MainActor.run { Staat.shared.open(url: u) }
    }
}
