import SwiftUI

struct ContentView: View {
    @EnvironmentObject var vm: TradingViewModel
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("seenIntro") private var seenIntro = false
    @State private var tab = 0
    @State private var showVIP = false
    @Namespace private var pill

    private let tabs = [("chart.xyaxis.line", "چارت"), ("bell.fill", "سیگنال"), ("checkmark.shield", "پشتڕاستکردن"), ("gearshape", "ڕێکخستن")]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("SNRZ").font(.system(size: 20, weight: .heavy, design: .rounded)).tracking(3)
                Spacer()
                Button { showVIP = true } label: {
                    Label("VIP", systemImage: "crown.fill")
                        .font(.caption.bold()).foregroundStyle(Theme.gold)
                        .padding(.horizontal, 12).padding(.vertical, 7)
                        .background(Theme.gold.opacity(0.13), in: Capsule())
                        .overlay(Capsule().stroke(Theme.gold.opacity(0.4)))
                }
            }
            .padding(.horizontal, 18).padding(.vertical, 8)

            // هەموو تابەکان زیندوو دەمێننەوە تا چارت دووبارە بار نەبێت
            ZStack {
                page(0) { TradingViewChartView() }
                page(1) {
                    SignalListView(signals: vm.signals, activeZonesCount: vm.zones.filter { !$0.dead }.count,
                                   isDemo: vm.isDemoMode, onReload: { vm.reload() })
                }
                page(2) { ConfirmationView() }
                page(3) { SettingsView() }
            }

            HStack(spacing: 4) {
                ForEach(tabs.indices, id: \.self) { i in
                    Button { withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) { tab = i } } label: {
                        VStack(spacing: 3) {
                            Image(systemName: tabs[i].0).font(.system(size: 18, weight: .medium))
                            Text(tabs[i].1).font(.system(size: 10))
                        }
                        .foregroundStyle(tab == i ? Theme.accent : .gray)
                        .frame(maxWidth: .infinity).padding(.vertical, 8)
                        .background {
                            if tab == i { Capsule().fill(Theme.accent.opacity(0.14)).matchedGeometryEffect(id: "p", in: pill) }
                        }
                    }
                }
            }
            .padding(5).background(Theme.card, in: Capsule()).padding(.horizontal, 14).padding(.top, 6)
        }
        .background(Theme.bg.ignoresSafeArea())
        .sheet(isPresented: $showVIP) { VIPView().environmentObject(vm) }
        .fullScreenCover(isPresented: Binding(get: { !seenIntro }, set: { seenIntro = !$0 })) {
            IntroView { seenIntro = true }
        }
        .onAppear { vm.start() }
        .onChange(of: scenePhase) { phase in
            if phase == .active { vm.resumeLiveFeed() } else { vm.pauseLiveFeed() }
        }
        .preferredColorScheme(.dark)
    }

    private func page<V: View>(_ i: Int, @ViewBuilder _ content: () -> V) -> some View {
        content().opacity(tab == i ? 1 : 0).allowsHitTesting(tab == i).accessibilityHidden(tab != i)
    }
}
