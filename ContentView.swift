import SwiftUI

struct ContentView: View {
    @EnvironmentObject var vm: TradingViewModel
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            SNRZChartView(
                candles: vm.m30Candles,
                zones: vm.zones,
                signals: vm.signals,
                rsiValues: vm.rsiValues,
                statusMessage: vm.statusMessage,
                onReload: { vm.reload() }
            )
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

            SettingsView()
                .tabItem { Label("ڕێکخستن", systemImage: "gearshape") }
                .tag(3)
        }
        .onAppear {
            vm.start()
        }
        .preferredColorScheme(.dark)
    }
}
