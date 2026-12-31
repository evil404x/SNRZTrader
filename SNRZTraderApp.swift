import SwiftUI

@main
struct SNRZTraderApp: App {
    @StateObject private var viewModel = TradingViewModel()

    init() {
        // نیشانەی سێرڤەر، Token نییە
        UserDefaults.standard.set("server-proxy", forKey: "apiKey")
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(viewModel)
        }
    }
}