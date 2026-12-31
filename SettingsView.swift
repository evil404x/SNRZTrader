import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var vm: TradingViewModel
    @AppStorage("symbol") var symbol = "XAU/USD"
    @AppStorage("apiKey") var apiKey = ""
    @AppStorage("demoMode") var demoMode = false
    @AppStorage("freshSig") var freshSig = true
    @AppStorage("useTrend") var useTrend = true
    @AppStorage("requireRSI") var requireRSI = true
    @AppStorage("requireMomentum") var requireMomentum = true
    @AppStorage("requireNews") var requireNews = true

    @State private var keyDraft = ""
    @State private var applied: String?

    private let symbols = ["XAU/USD", "XAG/USD", "EUR/USD", "GBP/USD", "USD/JPY", "BTC/USD"]
    private var signature: String {
        "\(symbol)|\(apiKey)|\(demoMode)|\(freshSig)|\(useTrend)|\(requireRSI)|\(requireMomentum)|\(requireNews)"
    }

    var body: some View {
        NavigationView {
            Form {
                Section("بازاڕ") {
                    Picker("جووتە دراو", selection: $symbol) {
                        ForEach(symbols.contains(symbol) ? symbols : symbols + [symbol], id: \.self) { Text($0) }
                    }
                    Toggle("داتای Demo (ساختە)", isOn: $demoMode)
                }

                Section {
                    SecureField("OANDA Token یان TwelveData Key", text: $keyDraft)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button("پاشەکەوتکردنی Key") {
                        apiKey = MarketDataService.cleanKey(keyDraft)
                        keyDraft = apiKey
                    }
                    .disabled(keyDraft == apiKey)
                } footer: {
                    Text("بۆ نرخی خێرا Tokenی هەژماری Demoی OANDA دابنێ. بەبێ Key نرخەکان ساختەن.")
                }

                Section("فلتەرەکانی سیگنال") {
                    Toggle("سیگنال لەسەر VS/VRی پشتڕاستکراو", isOn: $freshSig)
                    Toggle("ئاراستەی H1", isOn: $useTrend)
                    Toggle("هەواڵی گرنگ", isOn: $requireNews)
                }

                Section("دۆخ") {
                    HStack { Text("سەرچاوە"); Spacer(); Text(vm.feedSource).foregroundColor(.gray) }
                    Text(vm.statusMessage).font(.caption).foregroundColor(.gray)
                    Button("نوێکردنەوەی داتا") { vm.reload() }
                }

                Section {
                    Text("Powered by sardarr").font(.headline).foregroundStyle(Theme.accent)
                }

                Section("ناساندن / Attribution") {
                    Link("TradingView Lightweight Charts™ — tradingview.com", destination: URL(string: "https://www.tradingview.com/")!)
                        .font(.caption)
                }
            }
            .themed()
            .navigationTitle("ڕێکخستن")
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
