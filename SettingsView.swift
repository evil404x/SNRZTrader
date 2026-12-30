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

    var body: some View {
        NavigationView {
            Form {
                Section("بازاڕ") {
                    TextField("Symbol (وەک XAU/USD)", text: $symbol)
                    SecureField("API Key (TwelveData)", text: $apiKey)
                    Toggle("داتای Demo (بێ API Key)", isOn: $demoMode)
                }

                Section("فلتەرەکانی پشتڕاستکردنەوە") {
                    Toggle("سیگنال لەسەر VS/VRی پشتڕاستکراو", isOn: $freshSig)
                    Toggle("فیلتەری ئاراستەی H1", isOn: $useTrend)
                    Toggle("فیلتەری RSI (M15)", isOn: $requireRSI)
                    Toggle("فیلتەری کاندڵی مۆمێنتەم", isOn: $requireMomentum)
                    Toggle("فیلتەری هەواڵی گرنگ", isOn: $requireNews)
                }

                Section("Live") {
                    HStack {
                        Text("دۆخ")
                        Spacer()
                        Text(vm.feedSource).foregroundColor(.gray)
                    }
                    HStack {
                        Text("نرخی ئێستا")
                        Spacer()
                        Text(String(format: "%.2f", vm.livePrice)).font(.system(.body, design: .monospaced))
                    }
                    HStack {
                        Text("کاتی داخرانی کاندڵ")
                        Spacer()
                        Text("\(vm.secondsToCandleClose) چرکە").foregroundColor(.gray)
                    }
                }

                Section {
                    Button {
                        vm.reload()
                    } label: {
                        HStack {
                            Image(systemName: "arrow.clockwise")
                            Text("پاشەکەوتکردن و نوێکردنەوەی داتا")
                        }
                        .frame(maxWidth: .infinity)
                    }
                }

                Section("دۆخ") {
                    Text(vm.statusMessage).font(.caption).foregroundColor(.gray)
                }

                Section("خشتەی PDF") {
                    Text("H4 → 30M (Skip H1)")
                    Text("H1 → 15M (Skip 30M)")
                    Text("M30 → 5M (Skip 15M)")
                }

                Section("هەواڵی گرنگ") {
                    Text("FOMC · NFP · CPI · PPI · PMI · Unemployment Claims").font(.caption)
                }

                Section("پارامیتەرەکان") {
                    Text("ATR Period: 14")
                    Text("RSI Period: 14")
                    Text("RSI Threshold: 30 / 70")
                    Text("Risk:Reward: 2.0")
                }

                // 🔽 ناساندنی TradingView (مەرجی مۆڵەتی Apache 2.0)
                Section("ناساندن / Attribution") {
                    Text("چارتەکە بە هێزی TradingView Lightweight Charts™ دروستکراوە.")
                        .font(.caption)
                        .foregroundColor(.gray)
                    Link("tradingview.com", destination: URL(string: "https://www.tradingview.com/")!)
                        .font(.caption)
                }
            }
            .navigationTitle("ڕێکخستن")
        }
    }
}
