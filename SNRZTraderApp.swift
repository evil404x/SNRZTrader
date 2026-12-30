import SwiftUI

@main
struct SNRZTraderApp: App {
    @StateObject private var viewModel = TradingViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(viewModel)
        }
    }
}