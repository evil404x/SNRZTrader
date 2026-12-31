import SwiftUI
import UserNotifications

@main
struct SNRZTraderApp: App {
    @UIApplicationDelegateAdaptor(PushDelegate.self) private var push
    @StateObject private var viewModel = TradingViewModel()

    init() {
        UNUserNotificationCenter.current().delegate = Banner.shared
        if let f = UIFont(name: "PeshangDes5-Bold", size: 17) {
            UINavigationBar.appearance().titleTextAttributes = [.font: f]
            UINavigationBar.appearance().largeTitleTextAttributes = [.font: f.withSize(32)]
            UISegmentedControl.appearance().setTitleTextAttributes([.font: f.withSize(13)], for: .normal)
        }
        // نیشانەی سێرڤەر، Token نییە
        UserDefaults.standard.set("server-proxy", forKey: "apiKey")
        UserDefaults.standard.set(false, forKey: "demoMode")
    }

    @AppStorage("lang") private var lang = "ku"

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(viewModel)
                .id(lang)
        }
    }
}
// نۆتیفیکەیشن تەنانەت کاتێک ئەپەکە کراوەیە
final class Banner: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    static let shared = Banner()
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler handler: @escaping (UNNotificationPresentationOptions) -> Void) {
        handler([.banner, .sound])
    }
}

final class PushDelegate: NSObject, UIApplicationDelegate {
    func application(_ app: UIApplication, didFinishLaunchingWithOptions o: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        app.registerForRemoteNotifications()
        return true
    }
    func application(_ app: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken data: Data) {
        let hex = data.map { String(format: "%02x", $0) }.joined()
        Task {
            var r = URLRequest(url: URL(string: apiURL + "?a=device")!)
            r.httpMethod = "POST"
            r.httpBody = try? JSONEncoder().encode(["device": hex])
            if let (_, res) = try? await URLSession.shared.data(for: r), (res as? HTTPURLResponse)?.statusCode == 200 {
                UserDefaults.standard.set(true, forKey: "pushOK")
            }
        }
    }
}
