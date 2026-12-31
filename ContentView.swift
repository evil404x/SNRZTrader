import SwiftUI

struct ContentView: View {
    @EnvironmentObject var vm: TradingViewModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            TradingViewChartView()
                .tabItem { Label("چارت", systemImage: "chart.xyaxis.line") }
                .tag(0)

            SignalListView(
                signals: vm.signals,
                activeZonesCount: vm.zones.filter { !$0.dead }.count,
                isDemo: vm.isDemoMode,
                onReload: { vm.reload() }
            )
            .tabItem { Label("سیگنالەکان", systemImage: "bell.fill") }
            .tag(1)

            ConfirmationView()
                .tabItem { Label("پشتڕاستکردن", systemImage: "checkmark.shield") }
                .tag(2)

            VIPView()
                .tabItem { Label("VIP", systemImage: "crown.fill") }
                .tag(4)

            SettingsView()
                .tabItem { Label("ڕێکخستن", systemImage: "gearshape") }
                .tag(3)
        }
        .onAppear {
            vm.start()
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                vm.resumeLiveFeed()
            } else {
                vm.pauseLiveFeed()
            }
        }
        .preferredColorScheme(.dark)
    }
}
