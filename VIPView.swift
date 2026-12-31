import SwiftUI

/// بەشی VIP ی تاقیکاری — هیچ پارەدان و هیچ پاراستنێکی ڕاستەقینەی نییە
struct VIPView: View {
    @EnvironmentObject var vm: TradingViewModel
    @AppStorage("vipDemo") private var isVIP = false

    var body: some View {
        NavigationView {
            List {
                if isVIP {
                    if vm.isDemoMode {
                        Text("DEMO — داتای هەڕەمەکی، ترەیدی پێ مەکە")
                            .foregroundColor(.orange)
                    }
                    Section("هەموو سیگنالەکان (\(vm.signals.count))") {
                        ForEach(vm.signals) { s in
                            VStack(alignment: .leading, spacing: 4) {
                                Text("\(s.isBuy ? "BUY" : "SELL") · \(s.name)")
                                    .font(.headline)
                                    .foregroundColor(s.isBuy ? .green : .red)
                                Text("E \(String(format: "%.2f", s.entry))  SL \(String(format: "%.2f", s.sl))  TP \(String(format: "%.2f", s.tp))")
                                    .font(.caption.monospaced())
                                Text("R:R \(String(format: "%.1f", s.rr)) · RSI \(String(format: "%.1f", s.rsiAtSignal))")
                                    .font(.caption2)
                                    .foregroundColor(.gray)
                            }
                        }
                    }
                    Section("زۆنە چالاکەکان") {
                        ForEach(vm.zones.filter { !$0.dead }) { z in
                            HStack {
                                Text(z.name()).font(.caption.bold())
                                Spacer()
                                Text("\(String(format: "%.2f", z.bot)) – \(String(format: "%.2f", z.top))")
                                    .font(.caption.monospaced())
                            }
                        }
                    }
                    Button("داخستنی VIP ی تاقیکاری", role: .destructive) { isVIP = false }
                } else {
                    Section {
                        Label("VIP (تاقیکاری)", systemImage: "crown.fill")
                            .font(.title2.bold())
                            .foregroundColor(.yellow)
                        Text("هەموو سیگنالەکان و زۆنە چالاکەکان لە یەک شوێن. ئەمە تەنها بۆ تاقیکردنەوەیە و هیچ پارەیەک وەرناگیرێت.")
                            .font(.caption)
                        Button("چالاککردنی Demo VIP") { isVIP = true }
                    }
                }
            }
            .navigationTitle("VIP")
        }
    }
}
