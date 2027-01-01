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
                if isDemo { Text(L("DEMO — داتای ساختە، ترەیدی پێ مەکە")).font(.k(.caption)).foregroundStyle(.orange) }
                if signals.isEmpty { Text(UserDefaults.standard.bool(forKey: "isVIP") ? L("هێشتا سیگنال نییە") : L("🔒 سیگنالەکان تەنها بۆ VIP ـن")).foregroundStyle(.secondary).padding(.top, 60) }
                ForEach(signals) { s in card(s) }
            }
            .padding(16)
        }
        .background(Theme.bg)
    }

    private func card(_ s: Signal) -> some View {
        let color = s.isBuy ? Theme.accent : Theme.sell
        let result = vm.outcome(s)
        let pip = pipSize(UserDefaults.standard.string(forKey: "symbol") ?? "XAU/USD")
        return VStack(spacing: 14) {
            HStack(spacing: 8) {
                Label(s.isBuy ? "BUY" : "SELL", systemImage: s.isBuy ? "arrow.up.right" : "arrow.down.right")
                    .font(.k(.headline)).foregroundStyle(.black)
                    .padding(.horizontal, 12).padding(.vertical, 5)
                    .background(color, in: Capsule())
                Spacer()
                if result != 0 {
                    Text(result == 1 ? L("بەسەرچوو · TP ✓") : L("بەسەرچوو · SL ✕"))
                        .font(.k(.caption)).foregroundStyle(result == 1 ? Theme.accent : Theme.sell)
                }
                Text(Date(timeIntervalSince1970: Double(s.time) / 1000), format: .dateTime.month().day().hour().minute())
                    .font(.k(.caption2)).foregroundStyle(.secondary)
            }
            Text(s.name).font(.k(.caption)).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: textF)
            HStack {
                value("SL", s.sl, pips: abs(s.entry - s.sl) / pip, Theme.sell)
                value("Entry", s.entry, pips: nil, .white)
                value("TP", s.tp, pips: abs(s.tp - s.entry) / pip, Theme.accent)
            }
            .environment(\.layoutDirection, .leftToRight)
            if result == 0, let lots = lotSize(s) {
                Text(String(format: "%.2f lot", lots.0) + " · " + String(format: "$%.2f ", lots.1) + L("مەترسی"))
                    .font(.k(.caption)).foregroundStyle(Theme.gold)
            }
            if result == 0, let price = vm.m5Candles.last?.close {
                progress(s, price: price)
            }
        }
        .padding(16)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(color.opacity(result == 0 ? 0.55 : 0.12)))
        .opacity(result == 0 ? 1 : 0.6)
        .contextMenu {
            Button {
                UIPasteboard.general.string = String(format: "%@  Entry %.6g  SL %.6g  TP %.6g", s.isBuy ? "BUY" : "SELL", s.entry, s.sl, s.tp)
            } label: { Label(L("کۆپی"), systemImage: "doc.on.doc") }
        }
    }

    /// لۆتی گونجاو بەپێی باڵانس و مەترسی لە ژمێرەری Lot
    private func lotSize(_ s: Signal) -> (Double, Double)? {
        let d = UserDefaults.standard
        guard let balance = Double(d.string(forKey: "lotBalance") ?? ""), let risk = Double(d.string(forKey: "lotRisk") ?? "1") else { return nil }
        let perLot = abs(dollarMove(d.string(forKey: "symbol") ?? "XAU/USD", from: s.entry, to: s.sl))
        guard perLot > 0 else { return nil }
        let lots = (balance * risk / 100 / perLot * 100 + 1e-9).rounded(.down) / 100
        return lots >= 0.01 ? (lots, lots * perLot) : nil
    }

    /// شوێنی نرخی ئێستا لە نێوان SL (چەپ) و TP (ڕاست)
    private func progress(_ s: Signal, price: Double) -> some View {
        let span = s.tp - s.sl
        let now = span == 0 ? 0 : min(max((price - s.sl) / span, 0), 1)
        let entry = span == 0 ? 0 : min(max((s.entry - s.sl) / span, 0), 1)
        return GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(LinearGradient(colors: [Theme.sell.opacity(0.5), Theme.accent.opacity(0.5)], startPoint: .leading, endPoint: .trailing))
                    .frame(height: 5)
                Rectangle().fill(.white.opacity(0.6)).frame(width: 2, height: 12)
                    .offset(x: (g.size.width - 2) * entry)
                Circle().fill(Theme.gold).frame(width: 12, height: 12)
                    .offset(x: (g.size.width - 12) * now)
            }
            .frame(height: 12)
        }
        .frame(height: 12)
        .environment(\.layoutDirection, .leftToRight)
    }

    private func value(_ title: String, _ v: Double, pips: Double?, _ color: Color) -> some View {
        VStack(spacing: 3) {
            Text(title).font(.k(.caption2)).foregroundStyle(.secondary)
            Text(String(format: "%.6g", v)).font(.k(.title3).monospacedDigit()).foregroundStyle(color)
            Text(pips.map { String(format: "%.0f pips", $0) } ?? " ").font(.k(.caption2)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}
