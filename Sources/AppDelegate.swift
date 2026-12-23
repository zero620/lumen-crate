import UIKit
import UserNotifications
import AVFoundation

@UIApplicationMain
class AppDelegate: UIResponder, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    var window: UIWindow?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        window = UIWindow(frame: UIScreen.main.bounds)
        let ud = UserDefaults.standard
        if ud.string(forKey: "token") != nil && ud.string(forKey: "base") != nil {
            window?.rootViewController = WebViewController()
        } else {
            window?.rootViewController = UINavigationController(rootViewController: PairViewController())
        }
        window?.makeKeyAndVisible()
        window?.backgroundColor = UIColor(red: 0.043, green: 0.059, blue: 0.102, alpha: 1)
        UNUserNotificationCenter.current().delegate = self
        registerNotifications()
        return true
    }

    func registerNotifications() {
        let skip = UNNotificationAction(identifier: "skip", title: "跳过", options: [])
        let go = UNNotificationAction(identifier: "go", title: "试音 / 抢单", options: [])
        let cat = UNNotificationCategory(identifier: "ORDER", actions: [skip, go],
                                         intentIdentifiers: [], options: [])
        let hit = UNNotificationCategory(identifier: "HIT", actions: [],
                                         intentIdentifiers: [], options: [])
        UNUserNotificationCenter.current().setNotificationCategories([cat, hit])
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let info = response.notification.request.content.userInfo
        let act = response.actionIdentifier
        if act == "skip" || act == "go" {
            if let src = info["source"] as? String, let oid = info["order_id"] as? String {
                Api.action(source: src, orderId: oid, action: act, words: []) { _ in
                    completionHandler()
                }
                return
            }
        }
        completionHandler()
    }
}
