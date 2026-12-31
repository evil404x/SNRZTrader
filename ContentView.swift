import SwiftUI

struct ContentView: View {
    @EnvironmentObject var vm: TradingViewModel
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("seenIntro") private var seenIntro = false
    @State private var tab = 0
    @State private var showVIP = false
    @Namespace private var pill
    @AppStorage("announce") private var announce = ""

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

            if !announce.isEmpty {
                Text(announce).font(.caption).frame(maxWidth: .infinity).padding(8)
                    .background(Theme.accent.opacity(0.14)).transition(.move(edge: .top))
            }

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
        .task {
            guard let url = URL(string: apiURL + "?a=config"),
                  let (data, _) = try? await URLSession.shared.data(from: url),
                  let c = try? JSONDecoder().decode([String: String].self, from: data) else { return }
            UserDefaults.standard.set(c["intro"], forKey: "intro")
            UserDefaults.standard.set(c["vip"], forKey: "vipText")
            withAnimation { announce = c["announce"] ?? "" }
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active { vm.resumeLiveFeed() } else { vm.pauseLiveFeed() }
        }
        .preferredColorScheme(.dark)
    }

    private func page<V: View>(_ i: Int, @ViewBuilder _ content: () -> V) -> some View {
        content().opacity(tab == i ? 1 : 0).scaleEffect(tab == i ? 1 : 0.96).offset(y: tab == i ? 0 : 14).allowsHitTesting(tab == i).accessibilityHidden(tab != i)
    }
}
