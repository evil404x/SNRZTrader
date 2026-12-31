import SwiftUI
import UserNotifications

@main
struct SNRZTraderApp: App {
    @StateObject private var viewModel = TradingViewModel()

    init() {
        UNUserNotificationCenter.current().delegate = Banner.shared
        // نیشانەی سێرڤەر، Token نییە
        UserDefaults.standard.set("server-proxy", forKey: "apiKey")
        UserDefaults.standard.set(false, forKey: "demoMode")
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(viewModel)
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
