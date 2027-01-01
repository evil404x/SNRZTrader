import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var vm: TradingViewModel
    @AppStorage("symbol") var symbol = "XAU/USD"
    @AppStorage("apiKey") var apiKey = ""
    @AppStorage("demoMode") var demoMode = false
    @AppStorage("freshSig") var freshSig = true
    @AppStorage("useTrend") var useTrend = true
    @AppStorage("rejectSig") var rejectSig = true
    @AppStorage("requireRSI") var requireRSI = true
    @AppStorage("requireMomentum") var requireMomentum = true
    @AppStorage("requireNews") var requireNews = true

    @AppStorage("newsAlert") var newsAlert = true
    @AppStorage("lang") var lang = "ku"
    @AppStorage("tgKey") var tgKey = ""

    @State private var keyDraft = ""
    @State private var applied: String?

    private let symbols = ["XAU/USD", "XAG/USD", "EUR/USD", "GBP/USD", "USD/JPY", "BTC/USD"]
    private var signature: String {
        "\(symbol)|\(apiKey)|\(demoMode)|\(freshSig)|\(useTrend)|\(requireRSI)|\(requireMomentum)|\(requireNews)|\(rejectSig)"
    }

    var body: some View {
        NavigationView {
            Form {
                Section("زمان / اللغة / Language") {
                    Picker("", selection: $lang) {
                        Text("کوردی").tag("ku")
                        Text("العربية").tag("ar")
                        Text("English").tag("en")
                    }
                    .pickerStyle(.segmented)
                }

                Section(header: H(L("بازاڕ"))) {
                    Picker(L("جووتە دراو"), selection: $symbol) {
                        ForEach(symbols.contains(symbol) ? symbols : symbols + [symbol], id: \.self) { Text($0) }
                    }
                }

                Section(header: H(L("فلتەرەکانی سیگنال"))) {
                    Toggle(L("سیگنال لەسەر VS/VRی پشتڕاستکراو"), isOn: $freshSig)
                    Toggle(L("ئاراستەی H1"), isOn: $useTrend)
                    Toggle(L("سیگنالی زوو لەسەر ڕیجێکشن"), isOn: $rejectSig)
                    Toggle(L("هەواڵی گرنگ"), isOn: $requireNews)
                    Toggle(L("ئاگادارکردنەوە پێش هەواڵ"), isOn: $newsAlert)
                        .onChange(of: newsAlert) { _ in vm.scheduleNewsAlerts() }
                }

                Section(header: H("Telegram")) {
                    SecureField("TG_KEY", text: $tgKey)
                }

                Section(header: H(L("دۆخ"))) {
                    HStack { Text(L("سەرچاوە")); Spacer(); Text(vm.feedSource).foregroundColor(.gray) }
                    Text(vm.statusMessage).font(.k(.caption)).foregroundColor(.gray)
                    Button(L("نوێکردنەوەی داتا")) { vm.reload() }
                }

                Section {
                    Text("Powered by sardarr").font(.k(.headline)).foregroundStyle(Theme.accent)
                }

            }
            .themed()
            .navigationTitle(L("ڕێکخستن"))
            .onAppear {
                keyDraft = apiKey
                if applied == nil { applied = signature }
            }
            // هەر گۆڕانکارییەک خۆکارانە جێبەجێ دەبێت
            .task(id: signature) {
                guard let old = applied, old != signature else { return }
                try? await Task.sleep(nanoseconds: 2_100_000_000)
                guard !Task.isCancelled else { return }
                applied = signature
                vm.reload()
            }
        }
    }
}
