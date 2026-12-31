import SwiftUI

struct SignalListView: View {
    let signals: [Signal]
    let activeZonesCount: Int
    let isDemo: Bool
    var onReload: (() -> Void)? = nil
    @EnvironmentObject var vm: TradingViewModel

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                HStack {
                    Text("\(signals.count) \(L("سیگنال")) · \(activeZonesCount) \(L("زۆن"))").foregroundStyle(.secondary)
                    Spacer()
                    if let onReload { Button(action: onReload) { Image(systemName: "arrow.clockwise") }.tint(Theme.accent) }
                }
                if isDemo { Text(L("DEMO — داتای ساختە، ترەیدی پێ مەکە")).font(.caption).foregroundStyle(.orange) }
                if signals.isEmpty { Text(UserDefaults.standard.bool(forKey: "isVIP") ? L("هێشتا سیگنال نییە") : L("🔒 سیگنالەکان تەنها بۆ VIP ـن")).foregroundStyle(.secondary).padding(.top, 60) }
                ForEach(signals) { s in
                    let o = vm.outcome(s)
                    card(s).opacity(o == 0 ? 1 : 0.45)
                        .overlay(alignment: .top) {
                            if o != 0 {
                                Text(o == 1 ? L("بەسەرچوو · TP ✓") : L("بەسەرچوو · SL ✕")).font(.caption.bold())
                                    .foregroundStyle(.black).padding(.horizontal, 10).padding(.vertical, 4)
                                    .background(o == 1 ? Theme.accent : Theme.sell, in: Capsule()).offset(y: -6)
                            }
                        }
                }
            }
            .padding(16)
        }
        .background(Theme.bg)
    }

    private func card(_ s: Signal) -> some View {
        let color = s.isBuy ? Theme.accent : Theme.sell
        return VStack(spacing: 12) {
            HStack {
                Text(s.isBuy ? "BUY" : "SELL").font(.headline.bold()).foregroundStyle(color)
                Text(s.name).font(.caption).foregroundStyle(.secondary)
                Spacer()
                Text(Date(timeIntervalSince1970: Double(s.time) / 1000), format: .dateTime.month().day().hour().minute())
                    .font(.caption2).foregroundStyle(.secondary)
            }
            HStack {
                value("Entry", s.entry, .white)
                value("SL", s.sl, Theme.sell)
                value("TP", s.tp, Theme.accent)
            }
            Text("R:R \(String(format: "%.1f", s.rr)) · RSI \(String(format: "%.1f", s.rsiAtSignal))")
                .font(.caption2).foregroundStyle(.secondary)
        }
        .padding(14)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(color.opacity(0.3)))
    }

    private func value(_ title: String, _ v: Double, _ color: Color) -> some View {
        VStack(spacing: 2) {
            Text(title).font(.caption2).foregroundStyle(.secondary)
            Text(String(format: "%.6g", v)).font(.subheadline.monospacedDigit().bold()).foregroundStyle(color)
        }
        .frame(maxWidth: .infinity)
    }
}
