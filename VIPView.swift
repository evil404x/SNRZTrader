import SwiftUI

/// بەشی VIP — دۆخی VIP لە سێرڤەرەوە دێت
struct VIPView: View {
    @EnvironmentObject var vm: TradingViewModel
    @StateObject private var account = AccountStore()

    var body: some View {
        NavigationView {
            List {
                if account.me?.vip == true {
                    VIPChannelCard(account: account).listRowBackground(Color.clear).listRowInsets(EdgeInsets())
                }
                VIPFeatures(unlocked: account.me?.vip == true)
                    .listRowBackground(Color.clear).listRowInsets(EdgeInsets())
                if account.me?.vip == true {
                    if vm.isDemoMode {
                        Text(L("DEMO — داتای هەڕەمەکی، ترەیدی پێ مەکە"))
                            .foregroundColor(.orange)
                    }
                    Section("\(L("هەموو سیگنالەکان")) (\(vm.signals.count))") {
                        ForEach(vm.signals) { s in
                            VStack(alignment: textH, spacing: 4) {
                                Text("\(s.isBuy ? "BUY" : "SELL") · \(s.name)")
                                    .font(.k(.headline))
                                    .foregroundColor(s.isBuy ? .green : .red)
                                Text("E \(String(format: "%.2f", s.entry))  SL \(String(format: "%.2f", s.sl))  TP \(String(format: "%.2f", s.tp))")
                                    .font(.k(.caption).monospaced())
                                Text("R:R \(String(format: "%.1f", s.rr)) · RSI \(String(format: "%.1f", s.rsiAtSignal))")
                                    .font(.k(.caption2))
                                    .foregroundColor(.gray)
                            }
                        }
                    }
                    Section(header: H(L("زۆنە چالاکەکان"))) {
                        ForEach(vm.zones.filter { !$0.dead }) { z in
                            HStack {
                                Text(z.name()).font(.k(.caption).bold())
                                Spacer()
                                Text("\(String(format: "%.2f", z.bot)) – \(String(format: "%.2f", z.top))")
                                    .font(.k(.caption).monospaced())
                            }
                        }
                    }
                }
                if let me = account.me {
                    Section(header: H(L("هەژمار"))) {
                        Text("\(me.username) · \(me.email)")
                        if !me.vip { Label(UserDefaults.standard.string(forKey: "vipText") ?? L("VIP چالاک نییە"), systemImage: "lock.fill") }
                        Button(L("نوێکردنەوە")) { Task { await account.refresh() } }
                        Button(L("چوونەدەرەوە"), role: .destructive) { account.logout() }
                    }
                } else {
                    LoginSections(account: account)
                }
                if !account.message.isEmpty { Text(account.message).foregroundColor(.red) }
            }
            .themed()
            .task { await account.refresh() }
            .navigationTitle("VIP")
        }
    }
}
