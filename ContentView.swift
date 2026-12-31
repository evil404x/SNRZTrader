import SwiftUI
import UserNotifications

struct ContentView: View {
    @EnvironmentObject var vm: TradingViewModel
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("seenIntro") private var seenIntro = false
    @State private var tab = 0
    @State private var showVIP = false
    @Namespace private var pill
    @AppStorage("announce") private var announce = ""
    @AppStorage("isVIP") private var isVIP = false
    @AppStorage("seenMsg") private var seenMsg = ""
    @State private var message = ""
    @State private var lock = ""
    @AppStorage("blockText") private var block = ""
    @State private var showNews = false

    private var tabs: [(String, String)] { [("chart.xyaxis.line", L("چارت")), ("bell.fill", L("سیگنال")), ("checkmark.shield", L("پشتڕاستکردن")), ("wrench.and.screwdriver", L("ئامرازەکان")), ("gearshape", L("ڕێکخستن")), ("person.crop.circle", L("هەژمار"))] }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("SNRZ").font(.system(size: 20, weight: .heavy, design: .rounded)).tracking(3)
                Spacer()
                Button { showNews = true } label: { Image(systemName: "newspaper.fill").padding(.horizontal, 8) }.tint(Theme.accent)
                Button { showVIP = true } label: {
                    Label(isVIP ? "VIP ✓" : "VIP", systemImage: isVIP ? "crown.fill" : "crown")
                        .font(.k(.caption).bold()).foregroundStyle(isVIP ? Color.black : Theme.gold)
                        .padding(.horizontal, 12).padding(.vertical, 7)
                        .background(Theme.gold.opacity(isVIP ? 1 : 0.13), in: Capsule())
                        .shadow(color: isVIP ? Theme.gold.opacity(0.7) : .clear, radius: 10)
                        .overlay(Capsule().stroke(Theme.gold.opacity(0.4)))
                }
            }
            .padding(.horizontal, 18).padding(.vertical, 8)

            if !announce.isEmpty {
                Text(announce).font(.k(.caption)).frame(maxWidth: .infinity).padding(8)
                    .background(Theme.accent.opacity(0.14)).transition(.move(edge: .top))
            }

            // هەموو تابەکان زیندوو دەمێننەوە تا چارت دووبارە بار نەبێت
            ZStack {
                page(0) { TradingViewChartView() }
                page(1) {
                    SignalListView(signals: vm.visibleSignals, activeZonesCount: vm.zones.filter { !$0.dead }.count,
                                   isDemo: vm.isDemoMode, onReload: { vm.reload() })
                }
                page(2) { ConfirmationView() }
                page(3) { ToolsView() }
                page(4) { SettingsView() }
                page(5) { AccountView() }
            }

            HStack(spacing: 4) {
                ForEach(tabs.indices, id: \.self) { i in
                    Button { withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) { tab = i } } label: {
                        VStack(spacing: 3) {
                            Image(systemName: tabs[i].0).font(.system(size: 18, weight: .medium))
                            Text(tabs[i].1).font(.custom("PeshangDes5-Bold", size: 10))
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
        .sheet(isPresented: $showNews) { NewsView() }
        .overlay {
            if !lock.isEmpty || !block.isEmpty {
                VStack(spacing: 18) {
                    Image(systemName: "lock.fill").font(.system(size: 54)).foregroundStyle(Theme.gold)
                    Text(block.isEmpty ? lock : block).font(.k(.headline)).multilineTextAlignment(.center).padding(30)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity).background(Theme.bg.ignoresSafeArea())
            }
        }
        .alert(L("پەیام"), isPresented: Binding(get: { !message.isEmpty }, set: { if !$0 { seenMsg = message; message = "" } })) {
            Button(L("باشە")) {}
        } message: { Text(message) }
        .task {
            await AccountStore().refresh()
            while !Task.isCancelled {
                if let url = URL(string: apiURL + "?a=config"),
                   let (data, _) = try? await URLSession.shared.data(for: signed(url)),
                   let c = try? JSONDecoder().decode([String: String].self, from: data) {
                    UserDefaults.standard.set(c["intro"], forKey: "intro")
                    UserDefaults.standard.set(c["vip"], forKey: "vipText")
                    announce = c["announce"] ?? ""
                    lock = c["lock"] ?? ""
                    block = c["block"] ?? ""
                    if !block.isEmpty { showVIP = false; showNews = false }
                    if let m = c["msg"], !m.isEmpty, m != seenMsg {
                        seenMsg = m
                        if !UserDefaults.standard.bool(forKey: "pushOK") {
                        let note = UNMutableNotificationContent()
                        note.title = "SNRZ Trader"; note.body = m; note.sound = .default
                        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: UUID().uuidString, content: note, trigger: nil), withCompletionHandler: nil)
                        }
                    }
                }
                try? await Task.sleep(nanoseconds: 60_000_000_000)
            }
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active { vm.resumeLiveFeed() } else { vm.pauseLiveFeed() }
        }
        .preferredColorScheme(.dark)
        .environment(\.font, .k(.body))
        .multilineTextAlignment(rtl ? .trailing : .leading)
    }

    private func signed(_ url: URL) -> URLRequest {
        var r = URLRequest(url: url)
        r.setValue(Vault.device, forHTTPHeaderField: "X-Device")
        r.setValue(deviceModel, forHTTPHeaderField: "X-Model")
        r.setValue(Vault.get("token") ?? "", forHTTPHeaderField: "X-Token")
        return r
    }

    private func page<V: View>(_ i: Int, @ViewBuilder _ content: () -> V) -> some View {
        content().opacity(tab == i ? 1 : 0).scaleEffect(tab == i ? 1 : 0.96).offset(y: tab == i ? 0 : 14).allowsHitTesting(tab == i).accessibilityHidden(tab != i)
    }
}
